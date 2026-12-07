"""Verify /chat against the real graph and Java HTTP client with local fixtures."""
from __future__ import annotations

import json
from datetime import datetime

import httpx
import pytest
from fastapi.testclient import TestClient

from app.api import main
from app.clients.booking_api import BookingApiClient
from app.graph.build import build_agent
from app.llm import FakeProvider
from app.tools.weather import ForecastClient

NOW = datetime(2099, 10, 27, 14)
COURT = {"id": 1, "nameSan": "Sân Pickleball Cầu Giấy", "diaChi": "Cầu Giấy, Hà Nội",
         "gioMoCua": "06:00 - 22:00", "khoangCachKm": 1.4}
OTHER_COURT = {"id": 2, "nameSan": "Sân Nghĩa Tân", "diaChi": "Cầu Giấy, Hà Nội"}
HISTORY = {"bookingDate": "2099-10-28", "timeStart": "19:00:00", "timeEnd": "19:30:00",
           "tenSan": COURT["nameSan"], "fieldId": "A1", "phoneNguoiDat": "private-customer",
           "phoneChuSan": "private-owner", "userId": 42}
AVAILABLE_CALL = {"tool": "court_availability", "club_name": "Cầu Giấy", "date": "2099-10-28",
                  "time_start": "19:00", "duration_minutes": 60}


class NoRetrieval:
    def search(self, *args, **kwargs):
        raise AssertionError("Tools use Java data directly")


def chat(monkeypatch, *, selected, endpoints=None, token=None, request=None, model=None, forecast=None):
    calls = []
    endpoints = endpoints or {}

    def java_stub(method, url, **kwargs):
        key = (method, httpx.URL(url).path)
        calls.append((key, kwargs))
        assert key in endpoints, f"Unexpected Java call: {key}"
        payload = endpoints[key]
        return payload if isinstance(payload, httpx.Response) else httpx.Response(200, json=payload)

    monkeypatch.setattr(httpx, "request", java_stub)
    llm = FakeProvider(queue=model or ['{"intent":"tools"}', json.dumps(selected)])
    graph = build_agent(llm=llm, store=NoRetrieval(), api=BookingApiClient("http://fixture.invalid"), forecast=forecast,
                        now=lambda: NOW)
    monkeypatch.setattr(main, "_agent", graph)
    headers = {"Authorization": token} if token else {}
    with TestClient(main.app) as client:
        response = client.post("/chat", json={"message": "Tra cứu giúp tôi", **(request or {})}, headers=headers)
    return response, calls, llm.calls


def assert_tool(response, name, status="ok"):
    assert response.status_code == 200, response.text
    payload = response.json()
    assert payload["intent"] == "advisory"
    assert payload["proposal"] is None
    assert payload["sources"] == []
    assert payload["tool"] == {"name": name, "status": status}
    return payload["answer"]


def test_payment_card_uses_private_read_endpoint_and_drops_gateway_details(monkeypatch):
    response, calls, prompts = chat(
        monkeypatch, selected={"tool": "booking_payment", "booking_id": 71},
        token="Bearer customer-fixture",
        request={"message": "Thanh toán đơn vừa đặt", "history": [
            {"role": "assistant", "content": "Đặt sân thành công! Đơn #71."},
            {"role": "assistant", "content": "Thanh toán đơn của bạn: private-replay"},
        ]},
        endpoints={("GET", "/api/payment/bookings/71"): {
            "bookingId": 71, "bookingDate": "2099-10-28", "amount": 180000, "status": "PENDING",
            "momoAvailable": True, "orderId": "internal-order", "payUrl": "private-gateway",
        }},
    )
    assert response.status_code == 200
    assert response.json()["tool"] == {"name": "booking_payment", "status": "ok", "payment": {
        "booking_id": 71, "booking_date": "2099-10-28", "amount": 180000, "status": "PENDING",
        "momo_available": True,
    }}
    assert response.headers["Cache-Control"] == "private, no-store"
    assert len(calls) == 1 and calls[0][1]["headers"]["Authorization"] == "Bearer customer-fixture"
    assert "private-gateway" not in response.text and "internal-order" not in response.text
    assert all("private-replay" not in msg.content for _, messages in prompts for msg in messages)


@pytest.mark.parametrize(("message", "token", "status", "reads"), [
    ("Thanh toán đơn 71", None, "auth_required", 0),
    ("Thanh toán MoMo", "session", "clarification", 0),
    ("Thanh toán đơn 71", "session", "clarification", 1),
])
def test_payment_requires_session_and_matching_booking_reference(monkeypatch, message, token, status, reads):
    response, calls, _ = chat(
        monkeypatch, selected={"tool": "booking_payment", "booking_id": 71}, token=token,
        request={"message": message},
        endpoints={("GET", "/api/payment/bookings/71"): httpx.Response(404)},
    )
    assert_tool(response, "booking_payment", status)
    assert len(calls) == reads


@pytest.mark.parametrize("nearby", [False, True])
def test_search_matches_vietnamese_and_only_uses_location_when_requested(monkeypatch, nearby):
    response, calls, prompts = chat(
        monkeypatch, selected={"tool": "find_courts", "query": "cau giay", "nearby": nearby},
        endpoints={("GET", "/api/sans"): [COURT, {"id": 3, "nameSan": "Sân Hà Đông"}]},
        token="Bearer public-test",
        request={"location": {"lat": 21.03, "lng": 105.79, "radius_km": 4}},
    )
    answer = assert_tool(response, "find_courts")
    assert COURT["nameSan"] in answer
    assert "Hà Đông" not in answer
    assert ("1.4 km" in answer) is nearby
    assert calls[0][1]["params"] == ({"lat": 21.03, "lng": 105.79, "banKinhKm": 4} if nearby else None)
    assert "Authorization" not in calls[0][1]["headers"]
    assert all("105.79" not in message.content for _, messages in prompts for message in messages)


def test_nearby_asks_for_location(monkeypatch):
    response, calls, _ = chat(monkeypatch, selected={"tool": "find_courts", "nearby": True})
    assert "vị trí" in assert_tool(response, "find_courts", "clarification")
    assert not calls


def test_prices_from_matching_club(monkeypatch):
    response, calls, _ = chat(
        monkeypatch, selected={"tool": "court_prices", "club_name": "cau giay"},
        endpoints={("GET", "/api/sans"): [COURT],
                   ("GET", "/api/fields/1/prices"): [{"nameField": "A1", "timeRange": "18:00-20:00",
                                                    "price": 120000}]},
    )
    assert "120.000 đ/ô 30 phút" in assert_tool(response, "court_prices")
    assert [key for key, _ in calls] == [("GET", "/api/sans"), ("GET", "/api/fields/1/prices")]


def test_router_and_tool_selector_receive_the_same_eight_turns(monkeypatch):
    history = [{"role": "user", "content": "Sân tôi chọn là Cầu Giấy"}] + [
        {"role": "user" if index % 2 else "assistant", "content": f"Tin nhắn {index}"}
        for index in range(7)
    ]
    response, _, prompts = chat(
        monkeypatch, selected={"tool": "court_prices", "club_name": "Cầu Giấy"},
        request={"message": "Xem giá sân đó", "history": [
            {"role": "assistant", "content": "Ngoài tám tin gần nhất"}, *history,
        ]}, endpoints={
            ("GET", "/api/sans"): [COURT],
            ("GET", "/api/fields/1/prices"): [],
        },
    )
    assert_tool(response, "court_prices")
    assert [task for task, _ in prompts] == ["router", "select_tool"]
    for _, messages in prompts:
        assert [(msg.role, msg.content) for msg in messages[1:-1]] == [
            (turn["role"], turn["content"]) for turn in history
        ]
        assert messages[-1].content == "Xem giá sân đó"


def test_ambiguous_court_asks_user_to_choose_before_querying_prices(monkeypatch):
    response, calls, _ = chat(
        monkeypatch, selected={"tool": "court_prices", "club_name": "Cầu Giấy"},
        endpoints={("GET", "/api/sans"): [COURT, OTHER_COURT]},
    )
    answer = assert_tool(response, "court_prices", "clarification")
    assert COURT["nameSan"] in answer and OTHER_COURT["nameSan"] in answer
    assert len(calls) == 1


def test_reviews_are_rendered_from_java(monkeypatch):
    response, _, prompts = chat(
        monkeypatch, selected={"tool": "court_reviews", "club_name": "cau giay"},
        endpoints={("GET", "/api/sans"): [COURT],
                   ("GET", "/api/reviews/1"): [{"rating": 4.5, "comment": "Sân sạch",
                                              "fullName": "fixture-reviewer", "avtUser": "fixture-avatar"}]},
    )
    answer = assert_tool(response, "court_reviews")
    assert "4.5/5 · Sân sạch" in answer
    assert "fixture-reviewer" not in answer and "fixture-avatar" not in answer
    assert all("Sân sạch" not in message.content for _, messages in prompts for message in messages)


@pytest.mark.parametrize("malformed", [False, True])
def test_live_availability_checks_overlap_and_rejects_malformed_data(monkeypatch, malformed):
    booked = [
        {"booking_date": "2099-10-28", "time_start": "19:00", "time_end": "19:30",
         "field_id": "A1"},
        {"booking_date": "2099-10-28", "time_start": "20:00:00", "time_end": "20:30:00",
         "field_id": "A2"},
    ]
    if malformed:
        booked[0]["time_end"] = None
    response, calls, _ = chat(
        monkeypatch, selected=AVAILABLE_CALL,
        endpoints={("GET", "/api/sans"): [COURT],
                   ("GET", "/api/fields/1/prices"): [{"nameField": "A1"}, {"nameField": "A2"}],
                   ("GET", "/api/bookings/booked-fields"): booked},
    )
    answer = assert_tool(response, "court_availability", "unavailable" if malformed else "ok")
    assert ("A2" in answer) is not malformed
    assert "A1" not in answer
    assert all(method == "GET" for (method, _), _ in calls)


def test_availability_needs_a_complete_interval(monkeypatch):
    response, calls, _ = chat(monkeypatch, selected={"tool": "court_availability", "club_name": "Cầu Giấy"})
    assert "thời lượng" in assert_tool(response, "court_availability", "clarification")
    assert not calls


def test_slot_suggestions_fit_window_and_skip_reserved_or_unpriced_intervals(monkeypatch):
    call = {**AVAILABLE_CALL, "time_start": None, "window_start": "18:01", "window_end": "21:00",
            "duration_minutes": 90}
    response, calls, _ = chat(monkeypatch, selected=call, endpoints={
        ("GET", "/api/sans"): [COURT],
        ("GET", "/api/fields/1/prices"): [
            {"nameField": "A1", "timeRange": "18:00-22:00", "price": 70000},
            {"nameField": "A2", "timeRange": "18:00-19:00", "price": 70000},
        ],
        ("GET", "/api/bookings/booked-fields"): [
            {"booking_date": call["date"], "field_id": "A1", "time_start": "18:00", "time_end": "19:00"},
        ],
    })
    answer = assert_tool(response, "court_availability")
    assert "19:00–20:30 · A1" in answer and "19:30–21:00 · A1" in answer
    assert "18:30" not in answer and "A2" not in answer
    assert len(calls) == 3


def test_services_show_public_menu_unit_prices(monkeypatch):
    response, calls, _ = chat(monkeypatch, selected={"tool": "court_services", "club_name": "Cầu Giấy"},
                              endpoints={
                                  ("GET", "/api/sans"): [COURT],
                                  ("GET", "/api/sans/1/services"): [
                                      {"name": "Nước suối", "category": "Đồ uống", "unit": "chai", "unitPrice": 9000},
                                  ],
                              })
    assert "Nước suối: 9.000 đ/chai" in assert_tool(response, "court_services")
    assert all("Authorization" not in kwargs["headers"] for _, kwargs in calls)


def test_weather_uses_hanoi_district_coordinates_and_selected_hours(monkeypatch):
    def weather_api(url, *, params, timeout):
        assert url == "https://api.weatherapi.com/v1/forecast.json"
        assert params["q"] == "21.035,105.829"
        assert params["days"] == 2
        return httpx.Response(200, request=httpx.Request("GET", url), json={"forecast": {"forecastday": [
            {"date": "2099-10-28", "hour": [
                {"time": "2099-10-28 18:00", "temp_c": 36, "chance_of_rain": 5},
                {"time": "2099-10-28 19:00", "temp_c": 24, "chance_of_rain": 66, "wind_kph": 15},
                {"time": "2099-10-28 20:00", "temp_c": 33, "chance_of_rain": 95},
            ]},
        ]}})

    monkeypatch.setattr(httpx, "get", weather_api)
    response, calls, _ = chat(monkeypatch, selected={
        "tool": "court_weather", "area_query": "Quận Ba Đình", "date": "2099-10-28", "time_start": "19:00",
    }, forecast=ForecastClient("fixture-weather"), endpoints={
        ("POST", "/api/sans/weather-location"): {"status": "ok", "label": "Quận Ba Đình, Hà Nội",
                                                   "latitude": 21.035, "longitude": 105.829},
    })

    answer = assert_tool(response, "court_weather")
    assert "Quận Ba Đình" in answer and "19:00–20:00" in answer
    assert "66%" in answer and "24°C" in answer and "mái che" in answer
    assert "95%" not in answer and "36°C" not in answer
    assert calls[0][1]["json"] == {"district": "Quận Ba Đình"}


def test_weather_rejects_dates_beyond_forecast_horizon(monkeypatch):
    response, calls, _ = chat(monkeypatch, selected={
        "tool": "court_weather", "area_query": "Ba Đình", "date": "2099-12-01",
    })
    assert "ngoài phạm vi dự báo" in assert_tool(response, "court_weather", "clarification")
    assert calls == []


@pytest.mark.parametrize("use_gps", [True, False])
def test_distance_uses_gps_or_user_supplied_origin(monkeypatch, use_gps):
    selected = {"tool": "court_distance", "club_name": "Cầu Giấy", "vehicle": "car"}
    selected["origin_query"] = "" if use_gps else "Hồ Hoàn Kiếm, Hà Nội"
    response, calls, prompts = chat(monkeypatch, selected=selected,
        request={"location": {"lat": 21.03, "lng": 105.79}}, endpoints={
            ("GET", "/api/sans"): [COURT],
            ("POST", "/api/sans/1/trip-estimate"): {"status": "ok", "mode": "road", "distanceMeters": 8236.6,
                "durationMillis": 996303, "originLabel": "Điểm xuất phát", "destinationApproximate": True},
        })
    answer = assert_tool(response, "court_distance")
    assert "8,2 km" in answer and "17 phút" in answer and "ô tô" in answer and "tham khảo" in answer
    origin = {"latitude": 21.03, "longitude": 105.79} if use_gps else {"origin": selected["origin_query"]}
    assert calls[-1][1]["json"] == {**origin, "vehicle": "car"}
    assert all("105.79" not in msg.content for _, messages in prompts for msg in messages)
    assert response.headers["Cache-Control"] == "private, no-store"


def test_community_search_returns_open_cards_without_private_fields(monkeypatch):
    game = {"id": 8, "courtName": COURT["nameSan"], "address": COURT["diaChi"], "date": "2099-10-28",
            "start": "19:00:00", "end": "20:00:00", "capacity": 5, "guestCount": 3,
            "open": True, "closed": False, "organizer": "Private host"}
    response, calls, _ = chat(
        monkeypatch, selected={"tool": "find_community_games", "query": "cau giay", "date": game["date"]},
        token="Bearer customer", endpoints={
            ("GET", "/api/community/games"): [game, {**game, "id": 9, "guestCount": 5}],
        },
    )
    assert response.status_code == 200
    assert response.headers["Cache-Control"] == "private, no-store"
    assert response.json()["tool"]["games"] == [{
        "id": 8, "court_name": game["courtName"], "address": game["address"], "date": game["date"],
        "start": "19:00", "end": "20:00", "seats_left": 2,
    }]
    assert "Private host" not in response.text
    assert calls[0][1]["params"] == {"available": "true", "page": 0}
    assert calls[0][1]["headers"]["Authorization"] == "Bearer customer"


def test_community_search_requires_a_session(monkeypatch):
    response, calls, _ = chat(monkeypatch, selected={"tool": "find_community_games"})
    assert "đăng nhập" in assert_tool(response, "find_community_games", "auth_required")
    assert not calls


@pytest.mark.parametrize("token", [None, "Bearer expired-fixture"])
def test_history_needs_valid_auth(monkeypatch, token):
    response, calls, _ = chat(
        monkeypatch, selected={"tool": "my_bookings"}, token=token,
        endpoints={("GET", "/api/bookings/booked-user"): httpx.Response(401)},
    )
    assert "đăng nhập" in assert_tool(response, "my_bookings", "auth_required")
    assert len(calls) == int(bool(token))


def test_private_history_filters_and_does_not_replay_assistant_rows_to_model(monkeypatch):
    request = {"history": [{"role": "assistant", "content": "Lịch đặt sân của bạn:\nprivate-replay"}]}
    response, calls, prompts = chat(
        monkeypatch, selected={"tool": "my_bookings", "period": "upcoming"}, token="Bearer customer-fixture",
        request=request, endpoints={("GET", "/api/bookings/booked-user"): [
            HISTORY, {**HISTORY, "bookingDate": "2099-10-25", "tenSan": "Sân cũ"},
        ]},
    )
    answer = assert_tool(response, "my_bookings")
    assert "28/10/2099" in answer and "Sân cũ" not in answer
    assert response.headers["Cache-Control"] == "private, no-store"
    assert not any(value in answer for value in ("private-customer", "private-owner", "userId"))
    assert calls[0][1]["params"] is None
    assert calls[0][1]["headers"]["Authorization"] == "Bearer customer-fixture"
    assert not any(value in message.content for _, messages in prompts for message in messages
                   for value in ("private-replay", "Bearer customer-fixture", "private-customer"))


@pytest.mark.parametrize("selected", [
    {"tool": "create_booking", "club_id": 1},
    {"tool": "my_bookings", "userId": 42},
    {"tool": "find_courts", "lat": 21.03, "lng": 105.79},
])
def test_unknown_tool_or_arguments_do_not_trigger_java(monkeypatch, selected):
    response, calls, _ = chat(monkeypatch, selected=selected, token="Bearer fixture")
    payload = response.json()
    assert response.status_code == 200
    assert payload["intent"] == "advisory" and payload["proposal"] is None
    assert "tool" not in payload and not calls


def test_bad_location_is_rejected_before_model_call(monkeypatch):
    response, calls, prompts = chat(
        monkeypatch, selected={"tool": "find_courts"}, request={"location": {"lat": 91, "lng": 105.79}},
    )
    assert response.status_code == 422
    assert not calls and not prompts
