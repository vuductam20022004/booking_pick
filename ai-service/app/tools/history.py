"""Render only the booking history fields needed in chat."""
from __future__ import annotations

from datetime import date, datetime, time

from ..clients.booking_api import BookingApiClient, BookingApiError
from .catalog import MAX_ROWS, Clarification, rows, short_text
from .schema import MyBookings, PRIVATE_HISTORY_PREFIX


def booking_history(api: BookingApiClient, call: MyBookings, token: str, now: datetime) -> str:
    try:
        requested_date = date.fromisoformat(call.date) if call.date else None
    except ValueError as exc:
        raise Clarification("Ngày bạn muốn tra cứu chưa hợp lệ.") from exc

    entries = []
    for row in rows(api.my_bookings(token)):
        try:
            day = date.fromisoformat(row["bookingDate"])
            start = time.fromisoformat(row["timeStart"])
            end = time.fromisoformat(row["timeEnd"])
            if start.tzinfo or end.tzinfo or start >= end:
                raise ValueError("Invalid booking time interval")
        except (KeyError, TypeError, ValueError) as exc:
            raise BookingApiError("Unexpected booking history response") from exc
        if requested_date and day != requested_date:
            continue
        ongoing_or_upcoming = (day, end) > (now.date(), now.time())
        if (call.period == "upcoming" and not ongoing_or_upcoming
                or call.period == "past" and ongoing_or_upcoming):
            continue
        booking_id = row.get("bookingId")
        order = f" · Đơn #{booking_id}" if type(booking_id) is int and booking_id > 0 else ""
        entries.append((day, start, end, short_text(row.get("tenSan")), short_text(row.get("fieldId")), order))

    entries.sort(reverse=call.period != "upcoming")
    if not entries:
        return f"{PRIVATE_HISTORY_PREFIX} chưa có khung giờ khớp với yêu cầu."
    lines = "\n".join(f"- {day:%d/%m/%Y} · {start:%H:%M}–{end:%H:%M} · {club or 'Sân'}"
                      + (f" ({field})" if field else "") + order
                      for day, start, end, club, field, order in entries[:MAX_ROWS])
    return f"{PRIVATE_HISTORY_PREFIX} hiển thị {min(len(entries), MAX_ROWS)}/{len(entries)} khung giờ.\n{lines}"
