"""Check a requested interval against current booked slots."""
from __future__ import annotations

from datetime import date, datetime, time, timedelta

from ..booking.planner import (PlanError, SLOT_MINUTES, build_slots, check_not_past,
                               check_within_open_hours, free_fields, parse_open_hours)
from ..clients.booking_api import BookingApiClient, BookingApiError
from .catalog import MAX_ROWS, Clarification, _format_price, resolve_club, rows, short_text
from .schema import CourtAvailability


def _booked_on_day(api: BookingApiClient, club_id: int, day: str) -> list[dict]:
    booked = []
    try:
        for row in rows(api.booked_fields(club_id)):
            day_value = row["booking_date"]
            row_day = date.fromisoformat(day_value).isoformat()
            if row_day != day:
                continue
            start = time.fromisoformat(row["time_start"])
            end = time.fromisoformat(row["time_end"])
            field = short_text(row["field_id"])
            if not field or start.tzinfo or end.tzinfo or start >= end:
                raise ValueError("Invalid reserved slot")
            booked.append({"booking_date": day, "field_id": field.upper(),
                           "time_start": start.isoformat(), "time_end": end.isoformat()})
    except (KeyError, TypeError, ValueError) as exc:
        raise BookingApiError("Unexpected booked slot response") from exc
    return booked


def court_availability(api: BookingApiClient, call: CourtAvailability, now: datetime) -> str:
    missing = [label for value, label in zip(
        (call.club_name, call.date, call.duration_minutes),
        ("tên sân", "ngày chơi", "thời lượng"),
    ) if value is None]
    if missing:
        raise Clarification(f"Để kiểm tra lịch trống, bạn cho mình biết {', '.join(missing)} nhé.")
    if call.time_start is None:
        return _suggest_slots(api, call, now)
    slots = build_slots(call.time_start, call.duration_minutes)
    check_not_past(call.date, slots, now)
    club = resolve_club(api, call.club_name)
    hours = parse_open_hours(short_text(club.get("gioMoCua")))
    check_within_open_hours(slots, hours)
    name = short_text(club["nameSan"])
    prices = rows(api.field_prices(club["id"]))
    fields = _fields(prices, call, name)
    available = free_fields(fields, _booked_on_day(api, club["id"], call.date), call.date, slots)
    interval = f"{call.date}, {slots[0].time_start[:5]}–{slots[-1].time_end[:5]}"
    if not available:
        target = f"sân {fields[0]} ở {name}" if call.field_name else name
        return f"Mình chưa thấy sân con trống suốt khung {interval} tại {target}."
    caveat = " Mình chưa xác nhận được giờ mở cửa của sân." if hours is None else ""
    return (f"{name} chưa có lịch đặt cho {', '.join(available)} trong khung {interval}."
            f"{caveat} Lịch có thể thay đổi trước khi bạn xác nhận đặt.")


def _fields(prices: list[dict], call: CourtAvailability, name: str) -> list[str]:
    fields = sorted({field.upper() for row in prices if (field := short_text(row.get("nameField")))})
    if not fields:
        raise BookingApiError("No subcourt inventory in Java prices")
    if call.field_name:
        wanted = call.field_name.strip().upper()
        if wanted not in fields:
            raise Clarification(f"Mình chưa thấy sân con {wanted} ở {name}.")
        return [wanted]
    return fields


def _suggest_slots(api: BookingApiClient, call: CourtAvailability, now: datetime) -> str:
    check_not_past(call.date, [], now)
    build_slots("00:00", call.duration_minutes)
    if (call.window_start is None) != (call.window_end is None):
        raise Clarification("Bạn muốn tìm giờ trống từ mấy giờ đến mấy giờ?")
    try:
        earliest = time.fromisoformat(call.window_start) if call.window_start else time.min
        latest = time.fromisoformat(call.window_end) if call.window_end else time(23, 59)
    except ValueError as exc:
        raise PlanError("Khoảng giờ bạn muốn tìm chưa hợp lệ.") from exc
    if earliest >= latest:
        raise PlanError("Giờ kết thúc tìm kiếm cần muộn hơn giờ bắt đầu trong cùng ngày.")

    club = resolve_club(api, call.club_name)
    name = short_text(club["nameSan"])
    hours = parse_open_hours(short_text(club.get("gioMoCua")))
    if hours:
        earliest, latest = max(earliest, hours[0]), min(latest, hours[1])
    prices = rows(api.field_prices(club["id"]))
    fields = _fields(prices, call, name)
    bands: dict[str, list[tuple[time, time]]] = {field: [] for field in fields}
    for row in prices:
        field = short_text(row.get("nameField")).upper()
        band = parse_open_hours(short_text(row.get("timeRange")))
        if field in bands and band and _format_price(row.get("price")):
            bands[field].append(band)
    if not any(bands.values()):
        raise BookingApiError("No configured price bands for slot suggestions")
    booked = _booked_on_day(api, club["id"], call.date)
    day = date.fromisoformat(call.date)
    step = timedelta(minutes=SLOT_MINUTES)
    duration = timedelta(minutes=call.duration_minutes)
    cursor = datetime.combine(day, earliest) + timedelta(minutes=-earliest.minute % SLOT_MINUTES)
    cutoff = datetime.combine(day, latest)
    suggestions = []
    while cursor + duration <= cutoff and len(suggestions) < MAX_ROWS:
        if cursor > now:
            slots = build_slots(cursor.strftime("%H:%M"), call.duration_minutes)
            starts = [time.fromisoformat(slot.time_start) for slot in slots]
            priced = [field for field in fields
                      if all(any(begin <= start < end for begin, end in bands[field]) for start in starts)]
            free = free_fields(priced, booked, call.date, slots)
            if free:
                suggestions.append(f"- {cursor:%H:%M}–{cursor + duration:%H:%M} · {', '.join(free)}")
        cursor += step
    if not suggestions:
        return f"Mình chưa thấy khung trống {call.duration_minutes} phút phù hợp tại {name} ngày {call.date}."
    notice = "\nMình chưa xác nhận được giờ mở cửa của sân." if hours is None else ""
    return (f"Khung trống {call.duration_minutes} phút tại {name} ngày {call.date}:\n"
            + "\n".join(suggestions) + notice + "\nLịch có thể thay đổi trước khi bạn xác nhận đặt.")
