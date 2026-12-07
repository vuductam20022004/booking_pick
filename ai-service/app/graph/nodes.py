"""Cac nut cua do thi: dieu huong, FAQ, tu van, dat san."""
from __future__ import annotations

import logging
import re
from datetime import datetime
from functools import lru_cache
from pathlib import Path

import yaml
from pydantic import ValidationError

from ..booking.planner import (
    PlanError,
    build_slots,
    check_not_past,
    check_within_open_hours,
    free_fields,
    parse_open_hours,
    weekday_vi,
)
from ..clients.booking_api import BookingApiClient, BookingApiError
from ..booking.recurring import quote_weekly_booking
from ..hybrid import extract_amenity_tags, extract_district, hybrid_rerank
from ..llm import LLMError, LLMProvider, Message, parse_json_object
from ..retrieval import format_context
from ..textnorm import fold
from ..tools.availability import court_availability
from ..tools.catalog import (Clarification, court_by_id, court_prices, court_profile, court_reviews, court_services,
                             find_courts, resolve_club)
from ..tools.community import find_community_games
from ..tools.history import booking_history
from ..tools.payment import booking_payment
from ..tools.schema import (
    PRIVATE_HISTORY_PREFIX,
    PRIVATE_PAYMENT_PREFIX,
    TOOL_CALL,
    BookingPayment,
    CourtAvailability,
    CourtDistance,
    CourtWeather,
    FindCommunityGames,
    FindCourts,
    MyBookings,
    ToolResult,
)
from ..tools.travel import court_distance
from ..tools.weather import ForecastClient, WeatherUnavailable, court_point, court_weather, forecast_summary, FORECAST_DAYS
from ..vectorstore import VectorStore
from . import prompts
from .state import AgentState

log = logging.getLogger(__name__)

TOP_K = 5
HISTORY_TURNS = 8
VALID_INTENTS = ("faq", "advisory", "booking", "tools")
_FAQ_FILE = Path(__file__).resolve().parents[2] / "data" / "faq.yaml"


def _tokens(text: str) -> set[str]:
    return {t for t in re.findall(r"\w+", fold(text or "")) if len(t) >= 2}


@lru_cache(maxsize=1)
def _load_local_faq() -> list[dict]:
    if not _FAQ_FILE.is_file():
        return []
    try:
        data = yaml.safe_load(_FAQ_FILE.read_text(encoding="utf-8"))
        return [item for item in data if isinstance(item, dict)] if isinstance(data, list) else []
    except Exception as exc:
        log.warning("Khong doc duoc faq.yaml du phong: %s", exc)
        return []


def _safe_search(store: VectorStore, kind: str, query: str, limit: int) -> tuple[list[dict], bool]:
    try:
        return store.search(kind, query, limit=limit), True
    except Exception as exc:
        log.warning("Qdrant %s khong truy cap duoc (%s), dung du phong", kind, exc)
        return [], False


def _with_memory(system_prompt: str, state: AgentState) -> str:
    mem = (state.get("memory_summary") or "").strip()
    return f"{system_prompt}\n\n{mem}" if mem else system_prompt


def _fallback_faq_hits(query: str, limit: int = TOP_K) -> list[dict]:
    items = _load_local_faq()
    if not items:
        return []
    candidates = [
        {
            "doc_id": f"faq:{item.get('id', '?')}",
            "parent_doc_id": f"faq:{item.get('id', '?')}",
            "chunk_type": "faq",
            "question": str(item.get("question") or ""),
            "variants": item.get("variants") or [],
            "text": f"Hỏi: {item.get('question', '')}\nTrả lời: {item.get('answer', '')}",
        }
        for item in items
    ]
    return hybrid_rerank(query, candidates, limit=limit, has_dense=False)


def _fallback_club_hits(
    api: BookingApiClient | None,
    query: str,
    limit: int = TOP_K,
    *,
    require_match: bool = False,
) -> list[dict]:
    if api is None:
        return []
    try:
        clubs = api.list_clubs()
    except BookingApiError as exc:
        log.warning("Khong lay duoc danh sach san tu Java de du phong: %s", exc)
        return []
    if not isinstance(clubs, list):
        return []

    candidates: list[dict] = []
    for c in clubs:
        if not isinstance(c, dict) or not c.get("id") or not c.get("nameSan"):
            continue
        name = str(c.get("nameSan") or "")
        address = str(c.get("diaChi") or "")
        open_hours = str(c.get("gioMoCua") or "")
        amenities = str(c.get("tienIch") or "")
        district, district_folded = extract_district(address)
        amenity_tags = extract_amenity_tags(f"{amenities} {c.get('chuThich') or ''}")
        avg = c.get("diemTrungBinh")
        reviews = c.get("soLuotDanhGia") or 0
        summary = (
            f"Sân {name}. "
            + (f"Khu vực: {district}. " if district else "")
            + f"Địa chỉ: {address}. Giờ mở cửa: {open_hours}. Tiện ích: {amenities}."
            + (f" Đánh giá: {avg}/5 ({reviews} lượt)." if avg and reviews else "")
        )
        candidates.append({
            "kind": "san_profile",
            "doc_id": f"san:{c['id']}",
            "parent_doc_id": f"san:{c['id']}",
            "chunk_type": "overview",
            "san_id": c["id"],
            "name": name,
            "address": address,
            "district": district,
            "district_folded": district_folded,
            "open_hours": open_hours,
            "amenities": amenities,
            "amenity_tags": amenity_tags,
            "rating_avg": avg,
            "review_count": reviews,
            "summary_text": summary,
            "text": summary,
        })

    if not candidates:
        return []
    ranked = hybrid_rerank(query, candidates, limit=limit, has_dense=False)
    if require_match and query.strip():
        q_tokens = _tokens(query)
        matched = [
            h for h in ranked
            if (q_tokens & _tokens(f"{h.get('name', '')} {h.get('address', '')} {h.get('amenities', '')}"))
            or (fold(query) in fold(f"{h.get('name', '')} {h.get('address', '')}"))
        ]
        return matched[:limit]
    return ranked

# Cau noi khi LLM hong hoan toan (ca ban chinh lan ban du phong). Tha im lang
# tu choi con hon tra loi bua.
LLM_DOWN = (
    "Xin lỗi, trợ lý đang bận. Bạn thử lại sau ít phút, "
    "hoặc liên hệ chủ sân để được hỗ trợ ngay nhé."
)


def _history_messages(state: AgentState) -> list[Message]:
    """Reuse the same recent history in every reasoning step."""
    history = state.get("history") or []
    return [
        Message(role=item["role"], content=item["content"])
        for item in history[-HISTORY_TURNS:]
        if item.get("role") in ("user", "assistant") and item.get("content")
        and not (item["role"] == "assistant" and item["content"].lstrip().startswith(
            (PRIVATE_HISTORY_PREFIX, PRIVATE_PAYMENT_PREFIX)))
    ]


# ---------------------------------------------------------------- dieu huong

def make_router(llm: LLMProvider):
    def router(state: AgentState) -> dict:
        history = _history_messages(state)
        messages = [
            Message("system", _with_memory(prompts.ROUTER, state)),
            *history,
            Message("user", state["message"]),
        ]
        try:
            raw = llm.complete(messages, task="router", temperature=0.0, max_tokens=240)
            routing = parse_json_object(raw)
            intent = str(routing.get("intent", "")).strip().lower()
        except LLMError as exc:
            # Dieu huong hong khong duoc lam chet ca cuoc tro chuyen: FAQ la
            # nhanh an toan nhat, no chi doc ngu lieu va tra loi.
            log.warning("Dieu huong that bai (%s), mac dinh ve faq", exc)
            return {"intent": "faq"}

        if intent not in VALID_INTENTS:
            log.warning("Nhan y dinh la %r, khong hop le — ve faq", intent)
            return {"intent": "faq"}
        query = routing.get("search_query")
        if history and intent != "tools" and isinstance(query, str) and 0 < len(query.strip()) <= 200:
            return {"intent": intent, "search_query": query.strip()}
        return {"intent": intent}

    return router


# ---------------------------------------------------------------------- FAQ

def make_faq(llm: LLMProvider, store: VectorStore):
    def faq(state: AgentState) -> dict:
        query = state.get("search_query") or state["message"]
        hits, ok = _safe_search(store, "faq", query, limit=TOP_K)
        if not ok:
            hits = _fallback_faq_hits(query, limit=TOP_K)
        messages = [
            Message("system", prompts.FAQ.format(context=format_context(hits))),
            *_history_messages(state),
            Message("user", state["message"]),
        ]
        try:
            answer = llm.complete(messages, task="faq", max_tokens=8012).strip()
        except LLMError as exc:
            log.error("FAQ that bai: %s", exc)
            return {"answer": LLM_DOWN, "context": hits}
        return {"answer": answer, "context": hits}

    return faq


# ------------------------------------------------------------------- tu van

def make_advisory(llm: LLMProvider, store: VectorStore, api: BookingApiClient | None = None):
    def advisory(state: AgentState) -> dict:
        query = state.get("search_query") or state["message"]
        hits, ok = _safe_search(store, "san_profile", query, limit=TOP_K)
        if not ok:
            hits = _fallback_club_hits(api, query, limit=TOP_K)
        system = _with_memory(
            prompts.ADVISORY.format(
                context=format_context(hits), today=state.get("today", "")
            ),
            state,
        )
        messages = [
            Message("system", system),
            *_history_messages(state),
            Message("user", state["message"]),
        ]
        try:
            answer = llm.complete(messages, task="advisory", max_tokens=8012).strip()
        except LLMError as exc:
            log.error("Tu van that bai: %s", exc)
            return {"answer": LLM_DOWN, "context": hits}
        return {"answer": answer, "context": hits}

    return advisory


def make_tools(llm: LLMProvider, api: BookingApiClient, forecast: ForecastClient, now=datetime.now):
    def tools(state: AgentState) -> dict:
        current = now()
        history = _history_messages(state)
        messages = [
            Message("system", _with_memory(
                prompts.SELECT_TOOL.format(today=state.get("today") or current.date().isoformat()),
                state,
            )),
            *history,
            Message("user", state["message"]),
        ]
        try:
            selection = llm.complete(messages, task="select_tool", temperature=0.0, max_tokens=256)
        except LLMError:
            return {"answer": LLM_DOWN}
        try:
            call = TOOL_CALL.validate_python(parse_json_object(selection))
        except (LLMError, ValidationError):
            return {"answer": "Bạn muốn tìm sân, xem giờ trống, tra thời tiết, tính quãng đường hay tìm kèo Xé vé?"}

        token = state.get("auth_token")
        login = ("Bạn đăng nhập lại trong ứng dụng để xem lịch đặt sân của mình nhé." if token
                 else "Bạn đăng nhập trong ứng dụng để xem lịch đặt sân của mình nhé.")
        if isinstance(call, BookingPayment):
            login = "Bạn đăng nhập trong ứng dụng để xem thanh toán đơn của mình nhé."
        if isinstance(call, FindCommunityGames):
            login = "Bạn đăng nhập trong ứng dụng để tìm kèo Xé vé nhé."
        private_tool = isinstance(call, (MyBookings, FindCommunityGames, BookingPayment))
        if private_tool and not token:
            return {"answer": login, "tool": ToolResult(name=call.tool, status="auth_required")}

        games = None
        payment = None
        status = "ok"
        try:
            if isinstance(call, MyBookings):
                answer = booking_history(api, call, token, current)
            elif isinstance(call, BookingPayment):
                answer, payment = booking_payment(api, call, token, state["message"], history)
            elif isinstance(call, FindCourts):
                answer = find_courts(api, call, state.get("location"))
            elif isinstance(call, CourtAvailability):
                answer = court_availability(api, call, current)
            elif isinstance(call, CourtDistance):
                answer = court_distance(api, resolve_club(api, call.club_name), call.origin_query,
                                        state.get("location"), call.vehicle)
            elif isinstance(call, CourtWeather):
                club = resolve_club(api, call.club_name) if call.club_name else None
                try:
                    answer = court_weather(api, forecast, club, call, state.get("location"), current)
                except Clarification as exc:
                    answer, status = str(exc), "clarification"
                except (WeatherUnavailable, BookingApiError):
                    answer, status = "Mình chưa lấy được dự báo từ WeatherAPI.com lúc này.", "unavailable"
                if call.include_travel:
                    try:
                        if club is None:
                            raise Clarification("Bạn muốn tính quãng đường tới sân nào?")
                        answer += "\n\n" + court_distance(api, club, call.origin_query,
                                                          state.get("location"), call.vehicle)
                        status = "ok"
                    except Clarification as exc:
                        answer += "\n\n" + str(exc)
                    except BookingApiError:
                        answer += "\n\nMình chưa lấy được quãng đường lúc này."
            elif isinstance(call, FindCommunityGames):
                answer, games = find_community_games(api, call, token, current.date())
            else:
                club = resolve_club(api, call.club_name)
                render = {"court_prices": court_prices, "court_reviews": court_reviews,
                          "court_services": court_services}[call.tool]
                answer = render(api, club)
        except (Clarification, PlanError) as exc:
            return {"answer": str(exc), "tool": ToolResult(name=call.tool, status="clarification")}
        except BookingApiError as exc:
            if private_tool and exc.status_code in (401, 403):
                return {"answer": login, "tool": ToolResult(name=call.tool, status="auth_required")}
            log.warning("Cong cu %s khong doc duoc backend (status=%s)", call.tool, exc.status_code)
            return {
                "answer": "Mình chưa lấy được dữ liệu từ máy chủ. Bạn thử lại sau nhé.",
                "tool": ToolResult(name=call.tool, status="unavailable"),
            }
        return {"answer": answer, "tool": ToolResult(name=call.tool, status=status, games=games, payment=payment)}

    return tools


# ------------------------------------------------------------------ dat san

def _resolve_club(store: VectorStore, api: BookingApiClient | None, hint: str | None, message: str) -> dict | None:
    """Tim san tu ten nguoi dung noi: doi chieu danh muc Java va kho vector."""
    query = (hint or "").strip() or message
    fallback = _fallback_club_hits(api, query, limit=1, require_match=True)
    hits, ok = _safe_search(store, "san_profile", query, limit=1)
    if fallback:
        chosen = dict(fallback[0])
        if ok and hits and hits[0].get("san_id") == chosen.get("san_id"):
            if not chosen.get("open_hours") and hits[0].get("open_hours"):
                chosen["open_hours"] = hits[0]["open_hours"]
        return chosen
    if ok and hits:
        return hits[0]
    return None


def make_booking(llm: LLMProvider, store: VectorStore, api: BookingApiClient,
                 forecast: ForecastClient, now=datetime.now):
    def booking(state: AgentState) -> dict:
        today = state.get("today") or now().strftime("%Y-%m-%d")
        today_date = datetime.strptime(today, "%Y-%m-%d").date()

        hint_query = state.get("search_query") or state["message"]
        hint_hits, ok = _safe_search(store, "san_profile", hint_query, limit=4)
        if not ok:
            hint_hits = _fallback_club_hits(api, hint_query, limit=4)
        clubs_hint = "\n".join(
            f"- {h.get('name')} ({h.get('address')})"
            for h in hint_hits
        )
        system = _with_memory(
            prompts.EXTRACT_BOOKING.format(
                today=today, weekday=weekday_vi(today_date), clubs=clubs_hint
            ),
            state,
        )

        messages = [
            Message("system", system),
            *_history_messages(state),
            Message("user", state["message"]),
        ]
        try:
            raw = llm.complete(
                messages, task="extract_booking", temperature=0.0, max_tokens=400
            )
            extracted = parse_json_object(raw)
        except LLMError as exc:
            log.error("Trich thong tin dat san that bai: %s", exc)
            return {"answer": LLM_DOWN, "proposal": None}

        if extracted.get("repeat_weekly") is True or any(
            extracted.get(key) for key in ("repeat_weeks", "repeat_months", "repeat_until")
        ):
            user_messages = [msg.content for msg in messages if msg.role == "user"]
            return quote_weekly_booking(api, extracted, state.get("auth_token"), now(), user_messages)

        missing = _missing_fields(extracted)
        if missing:
            return {"answer": _ask_for_missing(llm, state, extracted, missing), "proposal": None}

        club = _resolve_club(store, api, extracted.get("club_name"), state["message"])
        if not club:
            return {
                "answer": "Mình chưa tìm ra sân bạn nói. Bạn cho mình biết tên sân hoặc khu vực nhé?",
                "proposal": None,
            }

        try:
            slots = build_slots(str(extracted["time_start"]), int(extracted["duration_minutes"]))
            check_within_open_hours(slots, parse_open_hours(club.get("open_hours")))
            check_not_past(str(extracted["date"]), slots, now())
        except PlanError as exc:
            return {"answer": str(exc), "proposal": None}
        except (TypeError, ValueError):
            return {
                "answer": "Mình chưa hiểu rõ giờ bạn muốn đặt. Bạn nói lại giúp mình giờ bắt đầu và chơi mấy tiếng nhé?",
                "proposal": None,
            }

        club_id = int(club["san_id"])
        booking_date = str(extracted["date"])

        try:
            prices = api.field_prices(club_id)
            booked = api.booked_fields(club_id)
        except BookingApiError as exc:
            log.error("Khong lay duoc tinh trang san: %s", exc)
            return {
                "answer": "Mình chưa kiểm tra được tình trạng sân lúc này. Bạn thử lại sau ít phút nhé.",
                "proposal": None,
            }

        all_fields = sorted({str(p["nameField"]) for p in prices if p.get("nameField")})
        wanted = (extracted.get("field_name") or "").strip().upper() or None
        candidates = [f for f in all_fields if f == wanted] if wanted else all_fields
        if wanted and not candidates:
            return {
                "answer": f"Sân {wanted} không có ở đây. Các sân hiện có: {', '.join(all_fields)}.",
                "proposal": None,
            }

        available = free_fields(candidates, booked, booking_date, slots)
        if not available:
            return {
                "answer": (
                    f"Khung giờ đó ở {club.get('name')} đã kín rồi. "
                    "Bạn thử giờ khác hoặc ngày khác giúp mình nhé?"
                ),
                "proposal": None,
            }

        field_name = available[0]
        details = [slot.as_detail(field_name) for slot in slots]

        token = state.get("auth_token")
        if not token:
            return {
                "answer": "Bạn đăng nhập giúp mình để xem báo giá và đề xuất đặt sân nhé.",
                "proposal": None,
            }

        try:
            quote = api.quote(club_id, booking_date, details, token)
        except BookingApiError as exc:
            log.error("Hoi gia that bai: %s", exc)
            return {
                "answer": "Mình chưa báo giá được lúc này. Bạn thử lại sau ít phút nhé.",
                "proposal": None,
            }

        proposal = {
            "clubId": club_id,
            "clubName": club.get("name"),
            "bookingDate": booking_date,
            "fieldName": field_name,
            "details": details,
            "totalHour": quote.get("totalHour"),
            "totalPrice": quote.get("totalPrice"),
            "items": quote.get("items", []),
        }
        try:
            live_court = court_by_id(api, club_id)
        except BookingApiError:
            live_court = {}
            log.warning("Khong lay duoc ho so san cho de xuat club=%s", club_id)
        profile = court_profile(live_court)
        if profile:
            proposal["court"] = profile
        answer = (
            f"Mình tìm được {club.get('name')}, sân {field_name}, "
            f"ngày {booking_date}, {slots[0].time_start[:5]}-{slots[-1].time_end[:5]} "
            f"({len(slots) * 30} phút), tổng {_money(quote.get('totalPrice'))}. "
            "Bạn xem chi tiết và xác nhận bên dưới để đặt nhé."
        )
        current = now()
        begin = datetime.fromisoformat(f"{booking_date}T{slots[0].time_start}")
        finish = datetime.fromisoformat(f"{booking_date}T{slots[-1].time_end}")
        point = court_point(live_court)
        if point and 0 <= (begin.date() - current.date()).days < FORECAST_DAYS:
            try:
                weather = forecast_summary(forecast, point, True, live_court["nameSan"], begin, finish, current.date())
                answer += "\n\n" + weather
            except (Clarification, WeatherUnavailable):
                if extracted.get("include_weather") is True:
                    answer += "\n\nMình chưa lấy được dự báo cho khung này."
        elif extracted.get("include_weather") is True:
            answer += "\n\nMình chưa có dự báo cho ngày này hoặc sân chưa có tọa độ."
        if extracted.get("include_travel") is True:
            try:
                travel = CourtDistance(tool="court_distance", club_name=proposal["clubName"],
                                       origin_query=extracted.get("origin_query"),
                                       vehicle=extracted.get("vehicle") or "motorcycle")
                answer += "\n\n" + court_distance(api, {"id": club_id, "nameSan": proposal["clubName"]},
                                                    travel.origin_query, state.get("location"), travel.vehicle)
            except Clarification as exc:
                answer += "\n\n" + str(exc)
            except (ValidationError, BookingApiError):
                answer += "\n\nMình chưa lấy được quãng đường lúc này."
        return {"answer": answer, "proposal": proposal}

    return booking


def _missing_fields(extracted: dict) -> list[str]:
    """Tin vao gia tri null hon la vao danh sach "missing" cua model.

    Model nhieu khi dien du cac truong roi van bo quen khong liet ke vao
    "missing", hoac nguoc lai. Lay hop cua hai nguon, nhung gia tri null moi
    la bang chung that.
    """
    required = {
        "club": "club_name",
        "date": "date",
        "time": "time_start",
        "duration": "duration_minutes",
    }
    missing = [label for label, key in required.items() if not extracted.get(key)]

    declared = extracted.get("missing")
    if isinstance(declared, list):
        for label in declared:
            if label in required and label not in missing and not extracted.get(required[label]):
                missing.append(label)
    return missing


_LABELS = {
    "club": "sân nào",
    "date": "ngày chơi",
    "time": "giờ bắt đầu",
    "duration": "chơi mấy tiếng",
}


def _ask_for_missing(llm: LLMProvider, state: AgentState, extracted: dict, missing: list[str]) -> str:
    known = ", ".join(f"{k}={v}" for k, v in extracted.items() if v and k != "missing") or "chưa có gì"
    labels = ", ".join(_LABELS.get(m, m) for m in missing)
    try:
        return llm.complete(
            [Message("system", prompts.BOOKING_ASK.format(missing=labels, known=known)),
             *_history_messages(state), Message("user", state["message"])],
            task="booking_ask",
            max_tokens=200,
        ).strip()
    except LLMError:
        # Khong co model thi hoi thang bang mau co san — van tron cau.
        return f"Bạn cho mình biết {labels} giúp mình nhé?"


def _money(value) -> str:
    try:
        return f"{int(value):,}".replace(",", ".") + "đ"
    except (TypeError, ValueError):
        return "—"
