"""Prepare a weekly series and obtain a read-only Java quote."""
from __future__ import annotations

from calendar import monthrange
from datetime import date, datetime, time, timedelta
import re

from ..clients.booking_api import BookingApiClient, BookingApiError
from ..textnorm import fold
from ..tools.catalog import Clarification, court_profile, resolve_club, short_text
from .planner import PlanError, build_slots, weekday_vi

WEEKDAY_TEXT = re.compile(
    r"\b(?:thứ|thu)\s*([2-7]|hai|ba|tư|tu|bốn|bon|năm|nam|sáu|sau|bảy|bay)\b|\b(?:chủ\s+nhật|chu\s+nhat)\b",
    re.IGNORECASE,
)
WEEKDAY_ISO = {"hai": 1, "ba": 2, "tu": 3, "bon": 3, "nam": 4, "sau": 5, "bay": 6}


def _user_weekday(messages: list[str]) -> int | None:
    for message in reversed(messages):
        days = set()
        for match in WEEKDAY_TEXT.finditer(message):
            day = match.group(1)
            days.add(7 if day is None else int(day) - 1 if day.isdigit() else WEEKDAY_ISO[fold(day)])
        if len(days) > 1:
            raise Clarification("Bạn muốn lặp vào thứ nào trong tuần? Mỗi chuỗi dùng một ngày cố định.")
        if days:
            return days.pop()
    return None


def quote_weekly_booking(api: BookingApiClient, extracted: dict, token: str | None, now: datetime,
                         user_messages: list[str]) -> dict:
    try:
        weekday = _user_weekday(user_messages)
    except Clarification as exc:
        return {"answer": str(exc)}
    if weekday is not None:
        extracted = {**extracted, "weekday": weekday}
    missing = []
    if not extracted.get("club_name"):
        missing.append("tên sân")
    if not extracted.get("weekday") and not extracted.get("date"):
        missing.append("thứ trong tuần")
    if not extracted.get("time_start"):
        missing.append("giờ bắt đầu")
    if not extracted.get("duration_minutes"):
        missing.append("thời lượng mỗi buổi")
    if not any(extracted.get(key) for key in ("repeat_until", "repeat_weeks", "repeat_months")):
        missing.append("ngày kết thúc hoặc số tuần, số tháng")
    if missing:
        return {"answer": f"Để đặt sân hằng tuần, bạn cho mình biết {', '.join(missing)} nhé?"}
    if not token:
        return {"answer": "Bạn đăng nhập để mình kiểm tra lịch và báo giá cho cả chuỗi nhé."}
    try:
        first, until, start, duration = weekly_window(extracted, now)
        club = resolve_club(api, extracted["club_name"])
        request = {"clubId": club["id"], "firstDate": first.isoformat(), "untilDate": until.isoformat(),
                   "timeStart": start.strftime("%H:%M"), "durationMinutes": duration}
        if field := short_text(extracted.get("field_name")):
            request["fieldName"] = field.upper()
        quote = api.recurring_quote(request, token)
    except (Clarification, PlanError) as exc:
        return {"answer": str(exc)}
    except BookingApiError:
        return {"answer": "Mình chưa lấy được báo giá cho chuỗi này. Bạn kiểm tra lại sân con và khung giờ nhé."}

    if not isinstance(quote, dict) or not quote.get("fieldName") or not quote.get("occurrences"):
        return {"answer": "Mình chưa nhận được báo giá đầy đủ cho chuỗi đặt sân."}
    conflicts = quote.get("conflicts")
    if conflicts:
        return {"answer": f"Sân {quote['fieldName']} có lịch bận ngày {', '.join(conflicts)}. "
                          "Bạn muốn đổi sân con, giờ bắt đầu hay khoảng ngày?"}
    name = club["nameSan"]
    days = len(quote["occurrences"])
    proposal = {"clubId": club["id"], "clubName": name, "bookingDate": first.isoformat(),
                "fieldName": quote["fieldName"], "totalPrice": quote["totalPrice"],
                "court": court_profile(club), "recurring": quote}
    price = f"{quote['totalPrice']:,}".replace(",", ".")
    answer = (f"Có {days} buổi {weekday_vi(first)} tại {name}, sân {quote['fieldName']}, "
              f"{start:%H:%M}–{quote['timeEnd'][:5]} từ {first:%d/%m/%Y}. Tổng {price} đ, trả tại sân. "
              "Bạn xem lịch bên dưới và xác nhận một lần để đặt cả chuỗi nhé.")
    return {"answer": answer, "proposal": proposal}


def weekly_window(extracted: dict, now: datetime) -> tuple[date, date, time, int]:
    try:
        start = time.fromisoformat(extracted["time_start"])
        duration = int(extracted["duration_minutes"])
        build_slots(start.strftime("%H:%M"), duration)
        if start.second or start.microsecond or start.tzinfo:
            raise ValueError("Unexpected time precision")
        weekday = extracted.get("weekday")
        if weekday is not None and (type(weekday) is not int or not 1 <= weekday <= 7):
            raise ValueError("Invalid weekday")
        if extracted.get("date"):
            first = date.fromisoformat(extracted["date"])
            if weekday is not None and first.isoweekday() != weekday:
                raise PlanError("Ngày bắt đầu và thứ trong tuần chưa khớp. Bạn muốn bắt đầu vào ngày nào?")
        else:
            offset = (weekday - now.isoweekday()) % 7
            first = now.date() + timedelta(days=offset)
            if datetime.combine(first, start) <= now:
                first += timedelta(days=7)
        if datetime.combine(first, start) <= now:
            raise PlanError("Buổi bắt đầu đã qua. Bạn chọn một ngày tương lai nhé?")

        if extracted.get("repeat_until"):
            until = date.fromisoformat(extracted["repeat_until"])
        elif (weeks := extracted.get("repeat_weeks")) is not None:
            if type(weeks) is not int or not 2 <= weeks <= 26:
                raise ValueError("Invalid number of weeks")
            until = first + timedelta(weeks=weeks - 1)
        else:
            months = extracted["repeat_months"]
            if type(months) is not int or not 1 <= months <= 6:
                raise ValueError("Invalid number of months")
            year, month_index = divmod(first.year * 12 + first.month - 1 + months, 12)
            month = month_index + 1
            until = date(year, month, min(first.day, monthrange(year, month)[1])) - timedelta(days=1)
    except PlanError:
        raise
    except (KeyError, TypeError, ValueError, OverflowError) as exc:
        raise PlanError("Bạn kiểm tra lại giờ chơi và thời hạn. Một chuỗi đặt hằng tuần có từ 2 đến 26 buổi.") from exc

    if not 7 <= (until - first).days < 26 * 7:
        raise PlanError("Một chuỗi đặt hằng tuần có từ 2 đến 26 buổi. Bạn chọn lại ngày kết thúc nhé?")
    return first, until, start, duration
