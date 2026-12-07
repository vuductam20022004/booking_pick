"""Live Spring/JWT integration against a disposable copy of the local SQL schema."""
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path
from threading import Barrier
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import ProxyHandler, Request, build_opener
from uuid import uuid4
import argparse
import json
import math
import os
import re
import shutil
import socket
import subprocess
import time

import pyodbc

ROOT = Path(__file__).resolve().parents[2]
BASE = "/api/community"
TABLES = ("users", "chuSan", "san", "booking", "booking_detail", "notifications")
MIGRATIONS = ROOT / "demo/src/main/resources/db/migration"


def migrate(cursor, filename):
    for batch in re.split(r"^GO\s*$", (MIGRATIONS / filename).read_text("utf-8"), flags=re.M):
        if batch.strip():
            cursor.execute(batch)
            while cursor.nextset():
                pass


def identity(cursor, table, columns, *values):
    placeholders = ", ".join("?" for _ in values)
    return cursor.execute(
        f"INSERT dbo.{table} ({columns}) OUTPUT INSERTED.id VALUES ({placeholders})", values
    ).fetchval()


def schema(cursor, migrations):
    for table in TABLES:
        defaults = cursor.execute(
            "SELECT c.name, d.definition FROM appDatSan.sys.default_constraints d "
            "JOIN appDatSan.sys.columns c ON d.parent_object_id = c.object_id "
            "AND d.parent_column_id = c.column_id WHERE d.parent_object_id = OBJECT_ID(?)",
            f"appDatSan.dbo.{table}",
        ).fetchall()
        cursor.execute(f"SELECT TOP (0) * INTO dbo.[{table}] FROM appDatSan.dbo.[{table}]")
        for column, expression in defaults:
            cursor.execute(f"ALTER TABLE dbo.[{table}] ADD DEFAULT {expression} FOR [{column}]")
        cursor.execute(f"ALTER TABLE dbo.[{table}] ADD PRIMARY KEY (id)")
    for migration in migrations:
        migrate(cursor, migration)
        migrate(cursor, migration)


def customer(cursor, api, name):
    email = f"{name.lower().replace(' ', '.')}@example.test"
    password = uuid4().hex
    status, _ = api("POST", "/api/user/register", data={
        "fullName": name, "email": email, "matKhau": password,
    })
    assert status == 200, status
    status, response = api("POST", "/api/auth/login", data={"email": email, "password": password})
    assert status == 200, status
    user = cursor.execute("SELECT id FROM dbo.users WHERE email = ?", email).fetchval()
    return user, response["token"]


def parallel(action, inputs):
    start = Barrier(len(inputs))

    def call(item):
        start.wait()
        return action(item)

    with ThreadPoolExecutor(max_workers=len(inputs)) as pool:
        return list(pool.map(call, inputs))


def check_court_and_games(cursor, api, live_map):
    host_id, host = customer(cursor, api, "Host")
    _, first = customer(cursor, api, "First")
    _, second = customer(cursor, api, "Second")
    owner = identity(cursor, "chuSan", "fullName, phone, email, matKhau, diaChi, ngayTao",
                     "Owner", "0102030405", "owner@example.test", "fixture", "Test", "2026-11-24")

    def court(address, lat=None, lng=None):
        return identity(cursor, "san",
                        "nameSan,diaChi,gioMoCua,chuThich,tienIch,rating,images,status,chu_san_id,latitude,longitude",
                        "Fixture", address, "08:00-22:00", "", "", "0", "", 1, owner, lat, lng)

    club = court("197 Trần Phú, Phường 4, Quận 5, Hồ Chí Minh")
    missing = court("Địa chỉ chưa đủ")
    approximate = court("Khu vực quận 5", 10.75654, 106.67802)
    assert api("GET", "/api/sans/9999999/map.png")[0] == 404
    assert api("GET", f"/api/sans/{missing}/map.png")[0] == 204
    assert api("GET", "/api/sans/9999999/map")[0] == 404
    assert api("GET", f"/api/sans/{missing}/map")[0] == 204
    assert api("GET", f"/api/sans/{approximate}/map/tiles/20/0/0")[0] == 404
    assert api("GET", f"/api/sans/{approximate}/map/tiles/16/-1/0")[0] == 404
    assert api("GET", f"/api/sans/{approximate}/map/tiles/16/0/0")[0] == 404
    assert api("GET", f"/api/sans/{approximate}/map/tiles/16/0/0?layer=street")[0] == 404
    assert api("GET", f"/api/sans/{approximate}/map/tiles/16/0/0?layer=hybrid")[0] == 400
    assert api("GET", "/api/sans/map/tiles/4/12/7")[0] == 404
    assert api("GET", "/api/sans/map/tiles/13/0/0")[0] == 404
    if live_map:
        status, directory = api("GET", "/api/sans/map/tiles/6/50/30")
        assert status == 200 and directory.startswith(b"\x89PNG\r\n\x1a\n")
        print("PASS directory map street tile at country zoom")
        for map_id in (club, approximate):
            status, png = api("GET", f"/api/sans/{map_id}/map.png")
            assert status == 200, (map_id, status)
            assert png.startswith(b"\x89PNG\r\n\x1a\n") and len(png) > 1000
        status, view = api("GET", f"/api/sans/{club}/map")
        assert status == 200 and view["approximate"] is False, view
        status, fallback = api("GET", f"/api/sans/{approximate}/map")
        assert status == 200 and fallback == {
            "latitude": 10.75654, "longitude": 106.67802, "approximate": True,
        }, fallback

        tiles = {"satellite": [], "street": []}
        for zoom, move in ((13, 0), (16, 0), (16, 1), (19, 0)):
            n = 1 << zoom
            x = int(n * (view["longitude"] + 180) / 360) + move
            y = int(n * (1 - math.asinh(math.tan(math.radians(view["latitude"]))) / math.pi) / 2)
            path = f"/api/sans/{club}/map/tiles/{zoom}/{x}/{y}"
            for layer, images in tiles.items():
                status, image = api("GET", f"{path}?layer={layer}")
                assert status == 200, (layer, zoom, x, y, status)
                signature = b"\x89PNG\r\n\x1a\n"
                signatures = (signature,) if layer == "street" else (signature, b"\xff\xd8\xff")
                assert len(image) > 1000 and image.startswith(signatures)
                images.append(image)
            assert tiles["street"][-1] != tiles["satellite"][-1]
            if zoom == 16 and move == 0:
                assert api("GET", path) == (200, tiles["satellite"][-1])
        assert all(images[1] != images[2] for images in tiles.values())
        print("PASS live VietMap street and satellite layers, MIME types, zoom, pan, and default layer")
    print("PASS missing coordinates and missing court handled")

    today = datetime.now(timezone(timedelta(hours=7))).date()
    booking = identity(cursor, "booking", "user_id,club_id,booking_date,total_hour,total_price,payment_method",
                       host_id, club, today + timedelta(days=2), 1, 90000, "CASH")
    slot = identity(cursor, "booking_detail", "booking_id,field_id,time_start,time_end,price",
                    booking, "A1", "09:00", "10:00", 90000)
    path = f"{BASE}/booking-slots/{slot}/game"
    assert api("GET", f"{BASE}/games")[0] == 401
    assert api("GET", path, host)[0] == 204
    assert api("POST", path, first, {"capacity": 1})[0] == 404
    assert api("POST", path, host, {"capacity": 0})[0] == 400
    assert api("POST", path, host, {"capacity": 1.5})[0] == 400

    posts = parallel(lambda _: api("POST", path, host, {"capacity": 1, "note": "Vào sân A1"}), [1, 2])
    assert all(status == 200 for status, _ in posts), posts
    assert posts[0][1]["id"] == posts[1][1]["id"]
    game = f"{BASE}/games/{posts[0][1]['id']}"
    status, feed = api("GET", f"{BASE}/games", first)
    assert status == 200 and feed[0]["note"] == "Vào sân A1", (status, feed)
    assert [row["id"] for row in api("GET", f"{BASE}/games?available=true", first)[1]] == [feed[0]["id"]]
    assert api("GET", game, first)[1]["guestCount"] == 0
    assert api("PUT", game + "/membership", host)[0] == 403
    assert api("PUT", game + "/close", second)[0] == 403
    results = parallel(lambda token: api("PUT", game + "/membership", token), [first, second])
    assert sorted(status for status, _ in results) == [200, 409], results
    winner, loser = (first, second) if results[0][0] == 200 else (second, first)
    assert api("GET", f"{BASE}/games?available=true", loser) == (200, [])
    assert api("GET", game, loser)[1]["guestCount"] == 1
    assert api("PUT", game + "/membership", winner)[1]["guestCount"] == 1
    assert api("GET", f"{BASE}/games?mine=true", winner)[1][0]["joined"]
    assert api("GET", f"{BASE}/games?mine=true", loser)[1] == []
    assert api("DELETE", game + "/membership", winner)[1]["guestCount"] == 0
    assert api("PUT", game + "/membership", loser)[1]["guestCount"] == 1
    assert api("PUT", game + "/close", host)[1]["closed"]
    assert api("GET", game, winner)[0] == 404
    assert api("PUT", game + "/membership", winner)[0] == 409
    assert api("GET", f"{BASE}/games", winner)[1] == []
    assert api("GET", f"{BASE}/games?mine=true", loser)[1][0]["closed"]
    assert api("DELETE", game + "/membership", loser)[1]["guestCount"] == 0

    rejected = identity(cursor, "booking_detail", "booking_id,field_id,time_start,time_end,price,trang_thai_check_in",
                        booking, "A2", "09:00", "10:00", 90000, -1)
    assert api("POST", f"{BASE}/booking-slots/{rejected}/game", host, {"capacity": 1})[0] == 404
    past = identity(cursor, "booking", "user_id,club_id,booking_date,total_hour,total_price,payment_method",
                    host_id, club, today - timedelta(days=1), 1, 90000, "CASH")
    past_slot = identity(cursor, "booking_detail", "booking_id,field_id,time_start,time_end,price",
                         past, "A1", "09:00", "10:00", 90000)
    assert api("POST", f"{BASE}/booking-slots/{past_slot}/game", host, {"capacity": 1})[0] == 409
    print("PASS ownership, validation, duplicate publish, concurrent last seat, leave, close and expiry")


def check_friends_and_messages(cursor, api):
    alice_id, alice = customer(cursor, api, "An Nguyen")
    bob_id, bob = customer(cursor, api, "Binh Tran")
    _, outsider = customer(cursor, api, "Outsider")
    social = "/api/social"
    alice_to_bob = f"{social}/friends/{bob_id}"
    bob_to_alice = f"{social}/friends/{alice_id}"
    alice_thread = alice_to_bob + "/messages"
    bob_thread = bob_to_alice + "/messages"
    retry = {"clientId": str(uuid4()), "body": "Xin chào Bình 👋"}
    search = f"{social}/people?" + urlencode({"q": "binh"})
    assert api("GET", search)[0] == 401
    status, people = api("GET", search, alice)
    assert status == 200 and people == [{"id": bob_id, "fullName": "Binh Tran", "state": "NONE"}]
    assert api("GET", search, bob)[1] == []
    assert api("PUT", bob_to_alice + "/request", alice)[0] == 400
    assert api("GET", alice_thread, alice)[0] == 403
    assert api("POST", alice_thread, alice, retry)[0] == 403

    invites = parallel(lambda _: api("PUT", alice_to_bob + "/request", alice), [1, 2])
    assert all(status == 200 and value["state"] == "OUTGOING" for status, value in invites), invites
    assert cursor.execute("SELECT COUNT(*) FROM dbo.friendship").fetchval() == 1
    assert api("PUT", bob_to_alice + "/request", bob)[1]["state"] == "INCOMING"
    assert api("GET", social + "/friends?state=INCOMING", bob)[1][0]["id"] == alice_id
    assert api("PUT", alice_to_bob + "/accept", alice)[0] == 403
    assert api("POST", alice_thread, alice, retry)[0] == 403
    assert api("DELETE", bob_to_alice + "/request", bob)[0] == 204
    assert api("GET", social + "/friends?state=OUTGOING", alice)[1] == []
    assert api("PUT", alice_to_bob + "/request", alice)[1]["state"] == "OUTGOING"
    assert api("PUT", bob_to_alice + "/accept", bob)[1]["state"] == "FRIEND"
    assert api("PUT", bob_to_alice + "/accept", bob)[1]["state"] == "FRIEND"
    assert api("DELETE", alice_to_bob + "/request", alice)[0] == 409
    assert api("GET", social + "/friends", alice)[1][0]["id"] == bob_id
    assert api("GET", social + "/friends", bob)[1][0]["id"] == alice_id
    print("PASS name search, private account fields, duplicate requests, decline and authorized acceptance")

    sends = parallel(lambda _: api("POST", alice_thread, alice, retry), [1, 2])
    assert all(status == 200 and value["body"] == retry["body"] for status, value in sends), sends
    assert sends[0][1] == sends[1][1]
    first = sends[0][1]
    assert first["mine"] and datetime.fromisoformat(first["sentAt"]).utcoffset() == timedelta(0)
    assert api("POST", alice_thread, alice, {**retry, "body": "Đổi nội dung"})[0] == 409
    assert api("POST", alice_thread, alice, {"clientId": "abc", "body": "Tin nhắn"})[0] == 400
    assert api("POST", alice_thread, alice, {"clientId": str(uuid4()), "body": " "})[0] == 400
    status, inbox = api("GET", bob_thread, bob)
    assert status == 200 and inbox == [{**first, "mine": False}], (status, inbox)
    status, reply = api("POST", bob_thread, bob, {"clientId": str(uuid4()), "body": "Chào An!"})
    assert status == 200 and reply["mine"]
    assert api("GET", alice_thread + f"?after={first['id']}", alice)[1] == [{**reply, "mine": False}]
    assert api("GET", alice_thread, outsider)[0] == 403
    assert api("POST", alice_thread, outsider, retry)[0] == 403
    assert api("GET", alice_thread + f"?after={first['id']}&before={reply['id']}", alice)[0] == 400

    friendship = cursor.execute("SELECT id FROM dbo.friendship").fetchval()
    for index in range(50):
        cursor.execute("INSERT dbo.direct_message (friendship_id,sender_id,client_id,body) VALUES (?,?,?,?)",
                       friendship, bob_id, str(uuid4()), f"Fixture {index}")
    status, page = api("GET", alice_thread, alice)
    assert status == 200 and len(page) == 50 and page[-1]["body"] == "Fixture 49"
    assert api("GET", alice_thread + f"?before={page[0]['id']}", alice)[1] == [
        first, {**reply, "mine": False},
    ]
    assert len(api("GET", alice_thread + f"?after={first['id']}", alice)[1]) == 50
    print("PASS two-way Unicode messages, UTC, safe retry, private ACL and history cursors")


def check_community_groups(cursor, api):
    owner_id, owner = customer(cursor, api, "Club Host")
    guest_id, guest = customer(cursor, api, "Bình Pickleball")
    _, outsider = customer(cursor, api, "Other Visitor")
    base = f"{BASE}/groups"
    assert api("GET", base)[0] == 401
    payload = {
        "name": "Pickleball cuối tuần", "region": "Hà Nội", "description": "Giao lưu",
        "clientId": str(uuid4()), "visibility": "PUBLIC",
    }
    creations = parallel(lambda _: api("POST", base, owner, payload), [1, 2])
    assert all(status == 200 for status, _ in creations), creations
    public_id = creations[0][1]["id"]
    assert public_id == creations[1][1]["id"]
    public = f"{base}/{public_id}"
    discovered = api("GET", base + "?" + urlencode({"q": "ha noi"}), guest)[1]
    assert [(x["id"], x["canJoin"]) for x in discovered] == [(public_id, True)], discovered
    assert api("GET", public + "/messages", guest)[0] == 403
    joins = parallel(lambda _: api("PUT", public + "/membership", guest), [1, 2])
    assert all(status == 200 and data["memberCount"] == 2 for status, data in joins), joins
    assert api("DELETE", public + f"/members/{guest_id}", owner)[0] == 204
    assert api("PUT", public + "/membership", guest)[0] == 403
    assert api("GET", public + "/messages", guest)[0] == 403

    status, private_group = api("POST", base, owner, {
        **payload, "name": "Nhóm riêng", "visibility": "PRIVATE", "clientId": str(uuid4()),
    })
    assert status == 200, status
    group = f"{base}/{private_group['id']}"
    assert [x["id"] for x in api("GET", base, outsider)[1]] == [public_id]
    for method, suffix in (("GET", ""), ("GET", "/members"), ("GET", "/messages"),
                           ("PUT", "/invitation"), ("DELETE", "/invitation"), ("DELETE", "/membership")):
        assert api(method, group + suffix, outsider)[0] == 404, (method, suffix)
    assert api("PUT", group + f"/members/{guest_id}/invitation", owner)[0] == 403
    assert api("PUT", f"/api/social/friends/{guest_id}/request", owner)[0] == 200
    assert api("PUT", f"/api/social/friends/{owner_id}/accept", guest)[0] == 200
    invite = group + f"/members/{guest_id}/invitation"
    assert api("PUT", invite, owner)[0] == 204
    status, invites = api("GET", f"{base}?scope=INVITES", guest)
    assert status == 200 and [x["id"] for x in invites if x["invited"]] == [private_group["id"]], invites
    assert api("GET", group + "/messages", guest)[0] == 403
    assert api("PUT", group + "/membership", guest)[0] == 403
    assert api("DELETE", group + "/invitation", guest)[0] == 204
    assert api("GET", group, guest)[0] == 404
    assert api("PUT", invite, owner)[0] == 204
    assert api("DELETE", invite, owner)[0] == 204
    assert api("PUT", group + "/invitation", guest)[0] == 404
    assert api("PUT", invite, owner)[0] == 204
    assert api("PUT", group + "/invitation", guest)[1]["memberCount"] == 2
    assert api("GET", f"{base}?scope=MINE", guest)[1][0]["joined"]
    assert api("PUT", group + f"/owner/{owner_id}", guest)[0] == 403
    assert api("DELETE", group + "/membership", owner)[0] == 409
    print("PASS group discovery, idempotent creation/join, private ACL, invitation accept/decline/revoke")

    messages = group + "/messages"
    retry = {"clientId": str(uuid4()), "body": "Chào cả nhóm 🏓"}
    results = parallel(lambda _: api("POST", messages, guest, retry), [1, 2])
    assert all(status == 200 for status, _ in results), results
    first = results[0][1]
    assert first["id"] == results[1][1]["id"] and first["senderName"] == "Bình Pickleball"
    assert api("POST", messages, outsider, retry)[0] == 404
    assert api("POST", messages, guest, {**retry, "body": "Khác"})[0] == 409
    sends = parallel(lambda sender: api("POST", messages, sender, {
        "clientId": str(uuid4()), "body": "Tin gửi đồng thời",
    }), [owner, guest])
    assert all(status == 200 for status, _ in sends), sends
    for index in range(50):
        assert api("POST", messages, owner, {"clientId": str(uuid4()), "body": f"Tin {index}"})[0] == 200
    latest = api("GET", messages, guest)[1]
    assert len(latest["messages"]) == 50 and latest["hasMore"]
    older = api("GET", messages + f"?before={latest['messages'][0]['id']}", owner)[1]
    assert [x["id"] for x in older["messages"]] == sorted([first["id"], *[x["id"] for _, x in sends]])
    changes = api("GET", messages + "?after=0", owner)[1]
    assert changes["hasMore"] and len(changes["messages"]) == 50
    last = api("GET", messages + f"?after={changes['cursor']}", guest)[1]
    assert len(last["messages"]) == 3 and not last["hasMore"]
    assert [x["revision"] for x in changes["messages"] + last["messages"]] == list(range(1, 54))
    hide = messages + f"/{first['id']}/hidden"
    assert api("PUT", hide, guest)[0] == 403
    assert api("PUT", hide, owner)[0] == 204
    moderation = api("GET", messages + f"?after={latest['cursor']}", guest)[1]
    assert len(moderation["messages"]) == 1
    assert moderation["messages"][0]["id"] == first["id"]
    assert moderation["messages"][0]["hidden"] and moderation["messages"][0]["body"] is None
    assert api("POST", messages, guest, retry)[1]["body"] is None
    assert api("DELETE", group + f"/members/{guest_id}", owner)[0] == 204
    assert api("GET", messages, guest)[0] == 404
    assert api("POST", messages, guest, retry)[0] == 404
    assert api("PUT", invite, owner)[0] == 204
    assert api("PUT", group + "/invitation", guest)[0] == 200
    assert api("PUT", group + f"/owner/{guest_id}", owner)[1]["owner"] is False
    assert api("DELETE", group + "/membership", owner)[0] == 204
    assert api("GET", group + "/members", guest)[1] == [{
        "id": guest_id, "name": "Bình Pickleball", "owner": True, "invited": False,
    }]
    print("PASS chat retries, concurrent ordering, history and revisions, hide, revocation and owner transfer")


def run(cursor, db, log_path, live_map, checks=None, *, extra_flags=()):
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]

    def api(method, path, token=None, data=None, idempotency_key=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        if idempotency_key:
            headers["Idempotency-Key"] = idempotency_key
        body = json.dumps(data).encode() if data is not None else None
        request = Request(f"http://127.0.0.1:{port}{path}", body, headers, method=method)
        try:
            response = build_opener(ProxyHandler({})).open(request, timeout=18)
        except HTTPError as error:
            response = error
        with response:
            payload = response.read()
            media_type = response.headers.get_content_type()
            if response.status == 200 and "/map/tiles/" in path:
                expected_type = "image/png" if payload.startswith(b"\x89PNG\r\n\x1a\n") else "image/jpeg"
                assert media_type == expected_type, (path, media_type, expected_type)
            if media_type == "application/json":
                payload = json.loads(payload) if payload else None
            return response.status, payload

    java = os.environ.get("DATSAN_JAVA_EXE") or shutil.which("java")
    assert java
    flags = [
        "--server.address=127.0.0.1", f"--server.port={port}",
        f"--spring.datasource.url=jdbc:sqlserver://localhost:1433;databaseName={db};encrypt=true;trustServerCertificate=true",
        "--spring.sql.init.mode=never", "--app.security.migrate-plain-passwords=false",
        "--logging.level.root=WARN", *extra_flags,
    ]
    if not any(flag.startswith("--momo.enabled=") for flag in extra_flags):
        flags.append("--momo.enabled=false")
    jar = ROOT / "demo/target/demo-0.0.1-SNAPSHOT.jar"
    with log_path.open("w", encoding="utf-8") as log:
        app = subprocess.Popen([java, "-jar", str(jar), *flags], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 50
            while time.monotonic() < deadline and app.poll() is None:
                try:
                    if api("GET", "/api/sans/0/map.png")[0] == 404:
                        break
                except URLError:
                    pass
                time.sleep(0.3)
            else:
                raise RuntimeError(f"Spring unavailable. Inspect {log_path}")
            if checks is not None:
                checks(cursor, api, f"http://127.0.0.1:{port}")
            else:
                check_court_and_games(cursor, api, live_map)
                check_friends_and_messages(cursor, api)
                check_community_groups(cursor, api)
        finally:
            if app.poll() is None:
                app.terminate()
                app.wait(timeout=12)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live-map", action="store_true")
    args = parser.parse_args()
    db = "datsan_social_check_" + uuid4().hex[:12]
    output = ROOT / ".harness" / "community-integration"
    output.mkdir(parents=True, exist_ok=True)
    connection = ("DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost,1433;DATABASE=master;"
                  "Trusted_Connection=yes;TrustServerCertificate=yes;")
    with pyodbc.connect(connection, autocommit=True, timeout=5) as conn:
        cursor = conn.cursor()
        cursor.execute(f"CREATE DATABASE [{db}]")
        try:
            cursor.execute(f"USE [{db}]")
            schema(cursor, (
                "002_create_payment_transaction.sql",
                "011_community_games.sql",
                "012_friendship_messages.sql",
                "013_community_groups.sql",
            ))
            run(cursor, db, output / "server.log", args.live_map)
        finally:
            cursor.execute("USE master")
            cursor.execute(f"ALTER DATABASE [{db}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE")
            cursor.execute(f"DROP DATABASE [{db}]")


if __name__ == "__main__":
    main()
