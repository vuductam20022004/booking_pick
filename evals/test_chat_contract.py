"""Exercise the real /chat endpoint, graph and Java client with local fixtures."""
from __future__ import annotations

from datetime import datetime
import json
from pathlib import Path
import sys

import httpx
import pytest
from fastapi.testclient import TestClient

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ai-service"))
from app.api import main
from app.clients.booking_api import BookingApiClient
from app.graph.build import build_agent
from app.llm import FakeProvider

CASES = json.loads((Path(__file__).parent / "cases/chat.json").read_text(encoding="utf-8"))
BOOKING = json.dumps({"club_name": "Cầu Giấy", "date": "2099-10-28", "time_start": "19:00",
                      "duration_minutes": 60})


class FixtureStore:
    def search(self, kind, query, limit=5):
        if kind == "faq":
            return [{"doc_id": "faq:booking", "text": "Chọn sân trong ứng dụng."}]
        assert kind == "san_profile"
        return [{"doc_id": "san:1", "san_id": 1, "name": "Cầu Giấy", "address": "Hà Nội",
                 "open_hours": "05:00 - 22:00"}]


@pytest.mark.parametrize("case", CASES, ids=[case["id"] for case in CASES])
def test_chat_contract(case, monkeypatch):
    calls = []
    headers = {"Authorization": case["authorization"]} if "authorization" in case else {}
    responses = {
        "GET /api/fields/1/prices": [{"nameField": "A1", "price": 1000}],
        "GET /api/bookings/booked-fields": [],
        "GET /api/sans": [{"id": 1, "nameSan": "Sân Cầu Giấy", "diaChi": "Cầu Giấy, Hà Nội",
                          "images": "https://images.example.test/cau-giay.jpg"}],
        "POST /api/bookings/quote": {"totalHour": 1, "totalPrice": 270000, "items": []},
    }

    def java_stub(method, url, **kwargs):
        key = f"{method} {httpx.URL(url).path}"
        calls.append(key)
        assert key in responses, f"Unexpected Java call: {key}"
        if key == "POST /api/bookings/quote":
            assert kwargs["headers"]["Authorization"] == headers["Authorization"]
            assert kwargs["json"]["clubId"] == 1
            assert len(kwargs["json"]["details"]) == 2
        else:
            assert "Authorization" not in kwargs["headers"]
        return httpx.Response(200, json=responses[key])

    monkeypatch.setattr(httpx, "request", java_stub)
    llm = FakeProvider(queue=[BOOKING if value == "complete_booking" else value
                              for value in case["model"]])
    graph = build_agent(llm=llm, store=FixtureStore(), api=BookingApiClient("http://fixture.invalid"),
                        now=lambda: datetime(2099, 10, 27, 14))
    monkeypatch.setattr(main, "_agent", graph)
    with TestClient(main.app) as client:
        response = client.post("/chat", json=case["request"], headers=headers)
    assert response.status_code == 200, response.text
    data = response.json()
    assert data["answer"].strip()
    assert data["intent"] == case["intent"]
    assert data["sources"] == case.get("sources", [])
    assert calls == case["calls"]
    if "price" in case:
        assert data["proposal"]["totalPrice"] == case["price"]
        assert data["proposal"]["court"]["imageUrl"] == "https://images.example.test/cau-giay.jpg"
        assert "bookingId" not in data["proposal"]
    else:
        assert data["proposal"] is None
    if "history" in case["request"]:
        for task in ("router", "extract_booking", "booking_ask"):
            messages = next(messages for name, messages in llm.calls if name == task)
            assert any(message.content == "Tôi muốn đặt sân" for message in messages)
