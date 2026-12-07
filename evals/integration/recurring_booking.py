"""Authenticated series confirmation and overlap tests on disposable SQL Server data."""
from datetime import datetime, timedelta, timezone
from functools import partial
from uuid import uuid4
import argparse
import sys

import pyodbc

from court_community import ROOT, customer, identity, parallel, run, schema

SERIES = "/api/bookings/recurring"


def checks(cursor, api, base_url, *, live_agent=False):
    _, first_user = customer(cursor, api, "Weekly Fixture One")
    _, second_user = customer(cursor, api, "Weekly Fixture Two")
    owner = identity(cursor, "chuSan", "fullName, phone, email, matKhau, diaChi, ngayTao",
                     "Fixture", "0102030405", "owner@example.test", "fixture", "Test", "2026-11-24")
    club = identity(cursor, "san", "nameSan,diaChi,gioMoCua,chuThich,tienIch,rating,images,status,chu_san_id",
                    "Weekly Fixture Court", "Hà Nội", "08:00-22:00", "", "", "0", "", 1, owner)
    for field, price in (("A1", 100000), ("A2", 120000)):
        field_id = cursor.execute("INSERT dbo.field (FieldName) OUTPUT INSERTED.fieldId VALUES (?)", field).fetchval()
        link = cursor.execute("INSERT dbo.sanField (fieldId,sanID) OUTPUT INSERTED.sanFieldId VALUES (?,?)",
                              field_id, club).fetchval()
        cursor.execute("INSERT dbo.timeSlot (sanFieldId,TimeRange,Price) VALUES (?,?,?)", link, "08:00-22:00", price)

    first = datetime.now(timezone(timedelta(hours=7))).date() + timedelta(days=7)
    second = first + timedelta(weeks=1)
    request = {"clubId": club, "fieldName": "A1", "firstDate": first.isoformat(),
               "untilDate": (first + timedelta(weeks=2)).isoformat(), "timeStart": "19:00", "durationMinutes": 60}

    def quote(data, token=first_user):
        status, result = api("POST", SERIES + "/quote", token, data)
        assert status == 200, (status, result)
        return result

    def confirm(preview, token, key):
        payload = {name: preview[name] for name in request}
        payload["expectedQuote"] = preview["quoteCode"]
        return api("POST", SERIES, token, payload, idempotency_key=key)

    def single(day, field="A1", token=second_user):
        return api("POST", "/api/bookings", token, {
            "clubId": club, "bookingDate": day.isoformat(), "paymentMethod": "LATER",
            "details": [{"fieldId": field, "timeStart": "19:00", "timeEnd": "19:30"}],
        }, idempotency_key=uuid4().hex)

    assert api("POST", SERIES + "/quote", data=request)[0] == 401
    preview = quote(request)
    assert preview["totalPrice"] == 600000 and len(preview["occurrences"]) == 3 and not preview["conflicts"]
    assert cursor.execute("SELECT COUNT(*) FROM dbo.booking").fetchval() == 0
    assert single(second)[0] == 200
    assert confirm(preview, first_user, "old-series")[0] == 409
    assert cursor.execute("SELECT COUNT(*) FROM dbo.booking").fetchval() == 1
    assert quote(request)["conflicts"] == [second.isoformat()]

    alternate = quote({**request, "fieldName": None})
    assert alternate["fieldName"] == "A2" and not alternate["conflicts"]
    results = parallel(lambda _: confirm(alternate, first_user, "same-series"), range(2))
    assert results[0] == results[1] and results[0][0] == 200, results
    receipt = results[0][1]
    assert len(receipt["bookings"]) == 3 and receipt["totalPrice"] == 720000
    assert cursor.execute("SELECT COUNT(*) FROM dbo.booking").fetchval() == 4
    assert single(first, field="A2")[0] == 409
    print("PASS authenticated quote, later conflict, fixed alternative field and atomic idempotent retry")

    race_day = first + timedelta(weeks=5)
    race = quote({**request, "firstDate": race_day.isoformat(), "untilDate": (race_day + timedelta(weeks=2)).isoformat()})
    results = parallel(lambda action: action(), [lambda: single(race_day), lambda: confirm(race, first_user, "race-series")])
    assert sorted(result[0] for result in results) == [200, 409], results
    saved = cursor.execute("SELECT COUNT(*) FROM dbo.booking WHERE booking_date >= ?", race_day).fetchval()
    assert saved == (3 if results[1][0] == 200 else 1), saved
    print("PASS single booking and recurring booking compete on the same database lock")

    later = race_day + timedelta(weeks=6)
    stale = quote({**request, "firstDate": later.isoformat(), "untilDate": (later + timedelta(weeks=1)).isoformat()})
    cursor.execute("UPDATE dbo.timeSlot SET Price = Price + 5000")
    stale_status, stale_error = confirm(stale, first_user, "stale-price")
    assert stale_status == 409 and str(stale_error["code"]) == "1015", stale_error
    assert cursor.execute("SELECT COUNT(*) FROM dbo.booking WHERE booking_date >= ?", later).fetchval() == 0
    print("PASS price change invalidates the quote before any occurrence is written")

    failed_day = later + timedelta(weeks=1)
    preview = quote({**request, "firstDate": later.isoformat(), "untilDate": failed_day.isoformat()})
    cursor.execute("ALTER TABLE dbo.booking ADD CONSTRAINT CK_fixture_booking_save_failure "
                   f"CHECK (booking_date <> CONVERT(date, '{failed_day.isoformat()}', 23))")
    try:
        status, error = confirm(preview, first_user, "forced-write-failure")
        assert status == 400 and str(error["code"]) == "1006", (status, error)
        assert cursor.execute("SELECT COUNT(*) FROM dbo.booking WHERE booking_date >= ?", later).fetchval() == 0
        assert cursor.execute("SELECT COUNT(*) FROM dbo.booking_series WHERE idempotency_key = ?",
                              "forced-write-failure").fetchval() == 0
    finally:
        cursor.execute("ALTER TABLE dbo.booking DROP CONSTRAINT CK_fixture_booking_save_failure")
    print("PASS write failure on a later occurrence rolls back the earlier booking and series receipt")

    if live_agent:
        check_agent(cursor, base_url, first_user, club)


def check_agent(cursor, base_url, token, club):
    sys.path.insert(0, str(ROOT / "ai-service"))
    from app.clients.booking_api import BookingApiClient
    from app.graph.build import build_agent

    class CatalogFixture:
        def search(self, kind, query, limit):
            return [{"san_id": club, "name": "Weekly Fixture Court", "address": "Hà Nội"}]

    graph = build_agent(store=CatalogFixture(), api=BookingApiClient(base_url))
    before = cursor.execute("SELECT COUNT(*) FROM dbo.booking").fetchval()
    result = graph.invoke({
        "message": "Giữ sân này cho tôi lúc 19h30 thứ tư hàng tuần trong 2 tháng, mỗi buổi 60 phút.",
        "history": [{"role": "user", "content": "Tôi chọn Weekly Fixture Court."}],
        "today": datetime.now(timezone(timedelta(hours=7))).date().isoformat(),
        "auth_token": f"Bearer {token}",
    })
    proposal = result.get("proposal")
    assert proposal and "recurring" in proposal, result.get("answer")
    quote = proposal["recurring"]
    assert quote["clubId"] == club and 8 <= len(quote["occurrences"]) <= 9, quote
    assert datetime.fromisoformat(quote["firstDate"]).isoweekday() == 3, quote
    assert cursor.execute("SELECT COUNT(*) FROM dbo.booking").fetchval() == before
    print("PASS live model resolves the court in chat history and quotes a two-month Wednesday series")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live-agent", action="store_true")
    args = parser.parse_args()
    database = "datsan_recurring_check_" + uuid4().hex[:12]
    output = ROOT / ".harness" / "recurring-integration"
    output.mkdir(parents=True, exist_ok=True)
    conn_str = ("DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost,1433;DATABASE=master;"
                "Trusted_Connection=yes;TrustServerCertificate=yes;")
    with pyodbc.connect(conn_str, autocommit=True, timeout=5) as conn:
        cursor = conn.cursor()
        cursor.execute(f"CREATE DATABASE [{database}]")
        try:
            cursor.execute(f"USE [{database}]")
            schema(cursor, ("002_create_payment_transaction.sql", "003_create_booking_idempotency.sql",
                            "014_recurring_booking.sql"))
            cursor.execute("""
                SELECT TOP (0) * INTO dbo.danhGia FROM appDatSan.dbo.danhGia;
                CREATE TABLE dbo.field (fieldId BIGINT IDENTITY PRIMARY KEY, FieldName NVARCHAR(100));
                CREATE TABLE dbo.sanField (sanFieldId BIGINT IDENTITY PRIMARY KEY, fieldId BIGINT, sanID BIGINT);
                CREATE TABLE dbo.timeSlot (sanFieldId BIGINT, TimeRange NVARCHAR(30), Price DECIMAL(18, 2));
                """)
            run(cursor, database, output / "server.log", False, checks=partial(checks, live_agent=args.live_agent))
        finally:
            cursor.execute("USE master")
            cursor.execute(f"ALTER DATABASE [{database}] SET SINGLE_USER WITH ROLLBACK IMMEDIATE")
            cursor.execute(f"DROP DATABASE [{database}]")


if __name__ == "__main__":
    main()
