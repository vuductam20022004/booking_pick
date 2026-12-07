"""Kiem thu ca do thi, khong goi LLM that va khong can Qdrant.

Nhung gi bai nay bao ve: dieu huong, rang buoc "khong cau chat nao tu dat
duoc san", cach xu ly khi LLM hong, va viec lo chuyen Qwen -> Gemini.
"""
from __future__ import annotations

from datetime import datetime

import pytest

from app.clients.booking_api import BookingApiError
from app.graph.build import build_agent
from app.llm import FakeProvider, LLMError, Message
from app.llm.factory import FallbackProvider
from app.tools.weather import WeatherUnavailable

NOW = datetime(2026, 10, 27, 14, 0)
TODAY = "2026-10-27"


# --------------------------------------------------------------- ban gia

class FakeStore:
    """Thay cho Qdrant. Tra ve ho so san co dinh."""

    def __init__(self, hits=None):
        self.hits = hits if hits is not None else [
            {
                "doc_id": "san:1",
                "text": "Sân San Pickleball Cau Giay. Giờ mở cửa: 05:00 - 22:00.",
                "san_id": 1,
                "name": "San Pickleball Cau Giay",
                "address": "Cau Giay, Ha Noi",
                "open_hours": "05:00 - 22:00",
            }
        ]
        self.queries: list[tuple[str, str]] = []

    def search(self, kind, query, limit=5):
        self.queries.append((kind, query))
        return self.hits[:limit]


class FakeApi:
    def __init__(self, booked=None, fail=None):
        self.booked = booked or []
        self.fail = fail
        self.quote_calls: list[tuple] = []

    def list_clubs(self):
        return [{"id": 1, "nameSan": "Sân Cầu Giấy", "diaChi": "Cầu Giấy, Hà Nội",
                 "images": "https://images.example.test/cau-giay.jpg"}]

    def field_prices(self, club_id):
        if self.fail == "prices":
            raise BookingApiError("hong")
        return [{"nameField": name, "timeRange": "18:00-23:00", "price": 150000}
                for name in ("A1", "A2")]

    def booked_fields(self, club_id):
        return self.booked

    def quote(self, club_id, booking_date, details, token):
        if self.fail == "quote":
            raise BookingApiError("hong")
        self.quote_calls.append((club_id, booking_date, details, token))
        return {
            "totalHour": len(details) // 2,
            "totalPrice": 150000 * len(details),
            "items": [],
        }


def run(llm, *, message, store=None, api=None, token="Bearer t", history=None, forecast=None):
    agent = build_agent(llm=llm, store=store or FakeStore(), api=api or FakeApi(), forecast=forecast,
                        now=lambda: NOW)
    return agent.invoke({
        "message": message,
        "history": history or [],
        "today": TODAY,
        "auth_token": token,
    })


# ------------------------------------------------------------- dieu huong

@pytest.mark.parametrize(
    "intent,expected",
    [("faq", "faq"), ("advisory", "advisory"), ("booking", "booking")],
)
def test_di_dung_nhanh(intent, expected):
    llm = FakeProvider(queue=['{"intent": "%s"}' % intent, "xong"])
    assert run(llm, message="gì đó")["intent"] == expected


def test_nhan_la_cho_khong_hop_le_thi_ve_faq():
    # Model doi khi tra ve nhan tu bia. Khong duoc tin, phai co nhanh an toan.
    llm = FakeProvider(queue=['{"intent": "mua_ve_may_bay"}', "xong"])
    assert run(llm, message="gì đó")["intent"] == "faq"


def test_dieu_huong_hong_thi_ve_faq_chu_khong_chet():
    class RouterBreaks(FakeProvider):
        def complete(self, messages, *, task="", **kw):
            if task == "router":
                raise LLMError("qua gio")
            return "tra loi binh thuong"

    result = run(RouterBreaks(), message="gì đó")
    assert result["intent"] == "faq"
    assert result["answer"] == "tra loi binh thuong"


def test_llm_hong_han_thi_xin_loi_chu_khong_bia():
    llm = FakeProvider(fail_with=LLMError("het han muc"))
    result = run(llm, message="làm sao để đặt sân")
    assert "Xin lỗi" in result["answer"]


# -------------------------------------------------------------- FAQ / tư vấn

def test_faq_co_truyen_ngu_lieu_xuong():
    store = FakeStore()
    llm = FakeProvider(queue=['{"intent": "faq"}'])
    result = run(llm, message="huỷ đơn thế nào", store=store)

    assert ("faq", "huỷ đơn thế nào") in store.queries
    assert [h["doc_id"] for h in result["context"]] == ["san:1"]


def test_tu_van_tim_trong_ho_so_san():
    store = FakeStore()
    llm = FakeProvider(queue=['{"intent": "advisory"}'])
    run(llm, message="sân nào gần cầu giấy", store=store)
    assert ("san_profile", "sân nào gần cầu giấy") in store.queries


def test_advisory_queries_qdrant_with_contextualized_follow_up():
    store = FakeStore()
    llm = FakeProvider(queue=[
        '{"intent":"advisory", "search_query":"Sân Cầu Giấy ở địa chỉ nào?"}',
        "Địa chỉ sân Cầu Giấy.",
    ])
    history = [{"role": "user", "content": "Tôi chọn sân Cầu Giấy"}]
    run(llm, message="Sân đó ở đâu?", history=history, store=store)
    assert store.queries == [("san_profile", "Sân Cầu Giấy ở địa chỉ nào?")]
    _, messages = llm.calls[-1]
    assert messages[-1].content == "Sân đó ở đâu?"
    assert messages[-2].content == history[0]["content"]


# ------------------------------------------------------------------ dat san

BOOKING_OK = '{"club_name": "Cau Giay", "date": "2026-10-28", "time_start": "19:00", ' \
             '"duration_minutes": 60, "field_name": null, "missing": []}'


def test_de_nghi_dat_san_co_gia_tu_server():
    api = FakeApi()
    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="đặt sân cầu giấy mai 7h tối 1 tiếng", api=api)

    proposal = result["proposal"]
    assert proposal["clubId"] == 1
    assert proposal["bookingDate"] == "2026-10-28"
    assert proposal["fieldName"] == "A1"
    assert len(proposal["details"]) == 2
    # Gia PHAI den tu server, khong duoc agent tu cong.
    assert api.quote_calls and proposal["totalPrice"] == 300000


def test_weekly_booking_uses_calendar_months_and_returns_only_a_proposal():
    class WeeklyApi(FakeApi):
        def recurring_quote(self, request, token):
            assert token == "Bearer t"
            assert request == {"clubId": 1, "firstDate": "2026-10-28", "untilDate": "2026-12-27",
                               "timeStart": "19:00", "durationMinutes": 90}
            return {**request, "fieldName": "A2", "timeEnd": "20:30", "totalPrice": 2550000,
                    "quoteCode": "fixture", "occurrences": [{"date": "2026-10-28", "totalPrice": 300000}],
                    "conflicts": []}

    llm = FakeProvider(queue=['{"intent":"booking"}',
        '{"repeat_weekly":true,"club_name":"Cầu Giấy","weekday":4,"repeat_months":2,'
        '"time_start":"19:00","duration_minutes":90}'])
    result = run(llm, message="Đặt sân Cầu Giấy mỗi thứ tư 19h trong 2 tháng, mỗi buổi 90 phút", api=WeeklyApi())
    assert result["proposal"]["recurring"]["fieldName"] == "A2"
    assert "xác nhận một lần" in result["answer"]


def test_weekly_booking_asks_for_exact_start_and_duration():
    llm = FakeProvider(queue=['{"intent":"booking"}',
        '{"repeat_weekly":true,"club_name":"Cầu Giấy","weekday":3,"repeat_months":2}'])
    result = run(llm, message="Giữ sân Cầu Giấy tối thứ tư hàng tuần trong hai tháng")
    assert result.get("proposal") is None
    assert "giờ bắt đầu" in result["answer"] and "thời lượng" in result["answer"]


@pytest.mark.parametrize("forecast_available", [True, False])
def test_booking_forecast_is_optional_and_uses_the_quoted_time(forecast_available):
    class LocatedApi(FakeApi):
        def list_clubs(self):
            return [{**super().list_clubs()[0], "latitude": 21.03, "longitude": 105.79}]

    class Forecast:
        def hourly(self, lat, lng, day, today):
            assert (lat, lng) == (21.03, 105.79)
            assert day.isoformat() == "2026-10-28"
            if not forecast_available:
                raise WeatherUnavailable("fixture offline")
            return [(datetime(2026, 10, 28, 19), 24, 70, 1183, 8, 1),
                    (datetime(2026, 10, 28, 20), 29, 5, 1000, 5, 0)]

    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="Đặt sân Cầu Giấy lúc 19h ngày mai, một tiếng",
                 api=LocatedApi(), forecast=Forecast())
    assert result["proposal"]["totalPrice"] == 300000
    assert ("WeatherAPI.com" in result["answer"]) is forecast_available
    if forecast_available:
        assert "70%" in result["answer"] and "24°C" in result["answer"]
        assert "29°C" not in result["answer"]


def test_thieu_thong_tin_thi_hoi_lai_chu_khong_doan():
    thieu = '{"club_name": null, "date": null, "time_start": null, ' \
            '"duration_minutes": null, "missing": ["club", "date", "time", "duration"]}'
    llm = FakeProvider(queue=['{"intent": "booking"}', thieu, "Bạn muốn đặt sân nào, ngày nào?"])
    result = run(llm, message="tôi muốn đặt sân")

    assert result["proposal"] is None
    assert "?" in result["answer"]


def test_model_bao_du_nhung_bo_trong_thi_van_hoi_lai():
    # Model dien "missing": [] nhung lai de date = null. Tin vao gia tri that,
    # khong tin vao loi khai cua model.
    noi_doi = '{"club_name": "Cau Giay", "date": null, "time_start": "19:00", ' \
              '"duration_minutes": 60, "missing": []}'
    llm = FakeProvider(queue=['{"intent": "booking"}', noi_doi, "Bạn đặt ngày nào?"])
    assert run(llm, message="đặt sân cầu giấy 7h tối")["proposal"] is None


def test_gio_ngoai_gio_mo_cua_bi_tu_choi():
    muon = '{"club_name": "Cau Giay", "date": "2026-10-28", "time_start": "23:00", ' \
           '"duration_minutes": 30, "missing": []}'
    llm = FakeProvider(queue=['{"intent": "booking"}', muon])
    result = run(llm, message="đặt sân cầu giấy mai 11h đêm")

    assert result["proposal"] is None
    assert "mở cửa" in result["answer"]


def test_gio_da_qua_bi_tu_choi():
    qua = '{"club_name": "Cau Giay", "date": "2026-10-27", "time_start": "09:00", ' \
          '"duration_minutes": 60, "missing": []}'
    llm = FakeProvider(queue=['{"intent": "booking"}', qua])
    result = run(llm, message="đặt sân cầu giấy hôm nay 9h sáng")

    assert result["proposal"] is None
    assert "đã qua" in result["answer"]


def test_kin_lich_thi_bao_het_cho():
    booked = [
        {"field_id": name, "time_start": "19:00:00", "time_end": "20:00:00",
         "booking_date": "2026-10-28"}
        for name in ("A1", "A2")
    ]
    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="đặt sân cầu giấy mai 7h tối", api=FakeApi(booked=booked))

    assert result["proposal"] is None
    assert "kín" in result["answer"]


def test_chua_dang_nhap_thi_khong_hoi_gia():
    api = FakeApi()
    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="đặt sân cầu giấy mai 7h tối", api=api, token=None)

    assert result["proposal"] is None
    assert "đăng nhập" in result["answer"]
    assert api.quote_calls == []


def test_hoi_gia_hong_thi_khong_de_nghi():
    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="đặt sân cầu giấy mai 7h tối", api=FakeApi(fail="quote"))
    assert result["proposal"] is None


def test_san_con_nguoi_dung_chon_khong_ton_tai():
    sai = '{"club_name": "Cau Giay", "date": "2026-10-28", "time_start": "19:00", ' \
          '"duration_minutes": 60, "field_name": "Z9", "missing": []}'
    llm = FakeProvider(queue=['{"intent": "booking"}', sai])
    result = run(llm, message="đặt sân Z9 cầu giấy mai 7h tối")

    assert result["proposal"] is None
    assert "A1, A2" in result["answer"]


# ------------------------------------------------------------ chuyen du phong

def test_qwen_hong_thi_chuyen_sang_gemini():
    qwen = FakeProvider(name="qwen", fail_with=LLMError("503"))
    gemini = FakeProvider(name="gemini", queue=['{"intent": "faq"}', "Gemini tra loi"])
    result = run(FallbackProvider(qwen, gemini), message="làm sao đặt sân")

    assert result["answer"] == "Gemini tra loi"
    assert len(gemini.calls) == 2  # ca dieu huong lan tra loi deu qua Gemini


def test_loi_logic_khong_bi_nuot_boi_lop_du_phong():
    # Chi LLMError moi duoc chuyen nha cung cap. Loi khac phai noi len,
    # khong duoc am tham che mat nguyen nhan that.
    class Boom(FakeProvider):
        def complete(self, messages, *, task="", **kw):
            raise ZeroDivisionError("loi that")

    gemini = FakeProvider(name="gemini")
    with pytest.raises(ZeroDivisionError):
        FallbackProvider(Boom(), gemini).complete([Message("user", "x")])
    assert gemini.calls == []


class FailingStore:
    def search(self, kind, query, limit=5):
        raise RuntimeError(f"Qdrant unavailable for {kind}")


def test_faq_falls_back_to_local_yaml_when_qdrant_unavailable():
    llm = FakeProvider(queue=['{"intent": "faq"}', "Vào tab Đặt Sân để chọn giờ."])
    result = run(llm, message="Làm thế nào để đặt sân?", store=FailingStore())

    assert result["intent"] == "faq"
    assert "Đặt Sân" in result["answer"]
    assert any(h["doc_id"].startswith("faq:") for h in result["context"])


def test_advisory_falls_back_to_java_catalog_when_qdrant_unavailable():
    llm = FakeProvider(queue=['{"intent": "advisory"}', "Bạn có thể chọn Sân Cầu Giấy."])
    result = run(llm, message="Gợi ý sân ở Cầu Giấy", store=FailingStore())

    assert result["intent"] == "advisory"
    assert "Cầu Giấy" in result["answer"]
    assert [h["doc_id"] for h in result["context"]] == ["san:1"]


def test_booking_falls_back_to_java_catalog_when_qdrant_unavailable():
    api = FakeApi()
    llm = FakeProvider(queue=['{"intent": "booking"}', BOOKING_OK])
    result = run(llm, message="đặt sân cầu giấy mai 7h tối 1 tiếng", store=FailingStore(), api=api)

    proposal = result["proposal"]
    assert proposal is not None
    assert proposal["clubId"] == 1
    assert proposal["fieldName"] == "A1"
    assert api.quote_calls and proposal["totalPrice"] == 300000
