"""Payment API and SQL Server locking checks with a loopback MoMo fixture."""
import argparse
from contextlib import contextmanager
from concurrent.futures import ThreadPoolExecutor
from datetime import date
from hashlib import sha256
import hmac
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import sys
import threading
import time
from uuid import uuid4

import pyodbc

from court_community import ROOT, customer, identity, parallel, run, schema

BASE = "/api/payment"
PARTNER, ACCESS, SECRET = "TEST_PARTNER", "fixture-access", "fixture-secret"


@contextmanager
def momo_stub():
    history = []
    controls = {"fail_create": False, "query_code": 7002, "query_amount": 180000}
    lock = threading.Lock()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *_):
            pass

        def do_POST(self):
            payload = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            with lock:
                history.append((self.path, payload))
                fail = controls["fail_create"]
                if self.path == "/create":
                    controls["fail_create"] = False
            if self.path == "/create":
                time.sleep(0.2)
                response = {**payload, "resultCode": 0, "payUrl": "https://checkout.example.test/pay",
                            "qrCodeUrl": "payment-fixture-qr", "deeplink": "momo://fixture"}
                response = {key: response[key] for key in ("partnerCode", "orderId", "requestId", "amount",
                                                            "resultCode", "payUrl", "qrCodeUrl", "deeplink")}
                self.send_response(503 if fail else 200)
            else:
                response = {"partnerCode": PARTNER, "orderId": payload["orderId"], "transId": 123,
                            "requestId": payload["requestId"], "amount": controls["query_amount"],
                            "resultCode": controls["query_code"]}
                self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(json.dumps(response).encode())

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server, ThreadPoolExecutor() as pool:
        pending = pool.submit(server.serve_forever)
        try:
            yield f"http://127.0.0.1:{server.server_port}", history, controls
        finally:
            server.shutdown()
            pending.result()


def ipn(order, *, amount=180000, code=0, valid=True):
    fields = {
        "amount": amount, "extraData": "", "message": "fixture", "orderId": order,
        "orderInfo": "fixture", "orderType": "momo_wallet", "partnerCode": PARTNER,
        "payType": "qr", "requestId": "fixture", "responseTime": 1234, "resultCode": code, "transId": 123,
    }
    raw = "&".join([f"accessKey={ACCESS}", *(f"{key}={value}" for key, value in fields.items())])
    return {**fields, "signature": hmac.new(SECRET.encode(), raw.encode(), sha256).hexdigest() if valid else "bad"}


def checks(cursor, api, base_url, history, controls, live_agent):
    user_id, owner = customer(cursor, api, "Payment Fixture Owner")
    _, other = customer(cursor, api, "Payment Fixture Other")
    booking_id = identity(cursor, "booking", "user_id,club_id,booking_date,total_hour,total_price,payment_method",
                          user_id, 1, date.today(), 1, 180000, "LATER")
    summary = f"{BASE}/bookings/{booking_id}"

    def start(alias, user=owner):
        return api("POST", f"{BASE}/create-momo?bookingId=BOOK_{booking_id}_{alias}&amount=1000", user)

    def poll(order):
        return api("GET", f"{BASE}/check-status?orderId={order}", owner)[1]

    assert api("GET", summary)[0] == 401
    assert api("GET", summary, other)[0] == api("GET", f"{BASE}/bookings/999", owner)[0] == 404
    assert start(5, other)[0] == 404 and not history
    status, snapshot = api("GET", summary, owner)
    assert status == 200 and snapshot["status"] == "UNPAID" and snapshot["amount"] == 180000
    print("PASS booking ownership and Java total without a gateway call")

    controls["fail_create"] = True
    assert start(1)[0] == 502
    results = parallel(start, [2, 3])
    assert results[0] == results[1] and results[0][0] == 200, results
    order_id = results[0][1]["orderId"]
    assert len(history) == 2 and history[0][1]["orderId"] == history[1][1]["orderId"] == order_id
    assert history[0][1]["requestId"] == history[1][1]["requestId"]
    assert all(payload["amount"] == 180000 for _, payload in history)
    assert cursor.execute("SELECT COUNT(*) FROM dbo.payment_transaction").fetchval() == 1
    print("PASS concurrent checkout and retry after gateway error reuse one attempt and stored amount")

    assert poll(f"BOOK_{booking_id}_2")["status"] == "PENDING"
    assert start(4)[1]["orderId"] == order_id
    assert api("POST", BASE + "/momo-ipn", data=ipn(order_id, valid=False))[0] == 204
    assert api("POST", BASE + "/momo-ipn", data=ipn(order_id, amount=1000))[0] == 204
    controls.update(query_code=0, query_amount=1000)
    assert poll(order_id)["status"] == "PENDING"
    controls.update(query_code=1005, query_amount=180000)
    assert poll(order_id)["status"] == api("GET", summary, owner)[1]["status"] == "FAILED"
    retried = start(6)[1]
    assert retried["orderId"] != order_id and retried["status"] == "PENDING"
    print("PASS pending result and invalid IPN cannot settle the order; expiry permits a fresh attempt")

    controls["query_code"] = 0
    new_id = retried["orderId"]
    ipn_status, polled = parallel(lambda action: action(), [
        lambda: api("POST", BASE + "/momo-ipn", data=ipn(new_id))[0], lambda: poll(new_id),
    ])
    assert ipn_status == 204 and polled["isPaid"] is True
    assert api("GET", summary, owner)[1]["status"] == "PAID"
    calls = len(history)
    paid = start(7)[1]
    assert paid["status"] == "PAID" and "qrCodeUrl" not in paid and "payUrl" not in paid
    assert len(history) == calls
    assert cursor.execute("SELECT COUNT(*) FROM dbo.payment_transaction WHERE status='PAID'").fetchval() == 1
    print("PASS signed callback and polling converge; already paid opens no new gateway transaction")
    if live_agent:
        check_agent(base_url, owner, booking_id)


def check_agent(base_url, token, booking_id):
    sys.path.insert(0, str(ROOT / "ai-service"))
    from fastapi.testclient import TestClient
    from app.api import main
    from app.clients.booking_api import BookingApiClient
    from app.graph.build import build_agent

    class NoRetrieval:
        def search(self, *args, **kwargs):
            raise AssertionError("The payment intent must use Java data")

    main._agent = build_agent(store=NoRetrieval(), api=BookingApiClient(base_url))
    headers = {"Authorization": f"Bearer {token}"}
    with TestClient(main.app) as client:
        for message, history in [
            (f"Kiểm tra thanh toán đơn {booking_id} giúp tôi.", []),
            ("Cho tôi thanh toán đơn vừa đặt bằng MoMo.", [
                {"role": "assistant", "content": f"Đặt sân thành công! Đơn #{booking_id}."},
            ]),
        ]:
            result = client.post("/chat", headers=headers, json={"message": message, "history": history}).json()
            assert result.get("tool", {}).get("payment", {}).get("status") == "PAID", result.get("answer")
            assert result["tool"]["payment"]["booking_id"] == booking_id
    print("PASS live model selects the payment tool by explicit ID and references the last booking")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live-agent", action="store_true")
    args = parser.parse_args()
    database = "datsan_payment_check_" + uuid4().hex[:12]
    output = ROOT / ".harness/payment-integration"
    output.mkdir(parents=True, exist_ok=True)
    connection = ("DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost,1433;DATABASE=master;"
                  "Trusted_Connection=yes;TrustServerCertificate=yes;")
    with pyodbc.connect(connection, autocommit=True, timeout=5) as db:
        cursor = db.cursor()
        cursor.execute(f"CREATE DATABASE [{database}]")
        try:
            cursor.execute(f"USE [{database}]")
            schema(cursor, ("002_create_payment_transaction.sql",))
            with momo_stub() as (url, history, controls):
                run(cursor, database, output / "server.log", False,
                    checks=lambda c, api, base_url: checks(c, api, base_url, history, controls, args.live_agent),
                    extra_flags=("--momo.enabled=true", f"--momo.endpoint={url}", f"--momo.partner-code={PARTNER}",
                                 f"--momo.access-key={ACCESS}", f"--momo.secret-key={SECRET}"))
        finally:
            cursor.execute("USE master")
            cursor.execute(f"ALTER DATABASE [{database}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE")
            cursor.execute(f"DROP DATABASE [{database}]")


if __name__ == "__main__":
    main()
