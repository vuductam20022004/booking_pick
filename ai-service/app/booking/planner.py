"""Bien yeu cau cua nguoi dung thanh cac o 30 phut cu the, bang Python thuan.

Day la ranh gioi quan trong nhat cua agent: **LLM chi duoc doc y dinh, khong
duoc tinh toan.** No noi "mai 7 gio toi, 2 tieng"; moi viec con lai — doi ra
ngay thang, cat thanh o 30 phut, kiem tra gio mo cua, tim san con trong — la
ma thuong, kiem duoc bang bai kiem thu, khong phu thuoc model hay nhiet do.

Model doan sai thi cung chi dan den mot cau hoi lai. Neu de model tu tinh o
gio thi no doan sai mot cach day tu tin va nguoi dung dat nham giờ.
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field as dataclass_field
from datetime import date as Date, datetime, time as Time, timedelta

SLOT_MINUTES = 30
MAX_DURATION_MINUTES = 240

_OPEN_HOURS = re.compile(r"(\d{1,2})[:h](\d{2})\s*-\s*(\d{1,2})[:h](\d{2})")


class PlanError(ValueError):
    """Yeu cau khong hop le — thong bao nay duoc dua thang cho nguoi dung."""


@dataclass
class Slot:
    time_start: str  # "HH:MM:SS"
    time_end: str

    def as_detail(self, field_name: str) -> dict[str, str]:
        return {
            "fieldId": field_name,
            "timeStart": self.time_start,
            "timeEnd": self.time_end,
        }


@dataclass
class Plan:
    club_id: int
    club_name: str
    booking_date: str
    field_name: str
    slots: list[Slot] = dataclass_field(default_factory=list)

    @property
    def details(self) -> list[dict[str, str]]:
        return [slot.as_detail(self.field_name) for slot in self.slots]


# ------------------------------------------------------------------ thoi gian

def parse_open_hours(raw: str | None) -> tuple[Time, Time] | None:
    """"05:00 - 22:00" -> (05:00, 22:00). Tra None neu khong doc duoc.

    Du lieu that co ca o ghi "5" hoac bo trong, nen khong doc duoc la chuyen
    binh thuong — khi do bo qua buoc kiem gio mo cua chu khong chan nguoi dung.
    """
    if not raw:
        return None
    match = _OPEN_HOURS.search(raw)
    if not match:
        return None
    try:
        start = Time(int(match.group(1)), int(match.group(2)))
        end = Time(int(match.group(3)), int(match.group(4)))
    except ValueError:
        return None
    return (start, end)


def build_slots(time_start: str, duration_minutes: int) -> list[Slot]:
    try:
        start = datetime.strptime(time_start, "%H:%M")
    except ValueError as exc:
        raise PlanError(f"Giờ bắt đầu không hợp lệ: {time_start!r}") from exc

    if start.minute % SLOT_MINUTES != 0:
        raise PlanError("Giờ bắt đầu phải vào đầu giờ hoặc đúng phút 30, ví dụ 19:00 hoặc 19:30.")
    if duration_minutes <= 0 or duration_minutes % SLOT_MINUTES != 0:
        raise PlanError("Thời lượng phải là bội số của 30 phút.")
    if duration_minutes > MAX_DURATION_MINUTES:
        raise PlanError(f"Mỗi lần chỉ đặt tối đa {MAX_DURATION_MINUTES // 60} tiếng.")

    slots: list[Slot] = []
    cursor = start
    for _ in range(duration_minutes // SLOT_MINUTES):
        nxt = cursor + timedelta(minutes=SLOT_MINUTES)
        slots.append(Slot(cursor.strftime("%H:%M:%S"), nxt.strftime("%H:%M:%S")))
        cursor = nxt

    if cursor.day != start.day:
        raise PlanError("Khung giờ vượt quá nửa đêm, bạn chọn giờ sớm hơn nhé.")
    return slots


def check_within_open_hours(slots: list[Slot], open_hours: tuple[Time, Time] | None) -> None:
    if not open_hours or not slots:
        return
    opens, closes = open_hours
    first = datetime.strptime(slots[0].time_start, "%H:%M:%S").time()
    last = datetime.strptime(slots[-1].time_end, "%H:%M:%S").time()
    if first < opens or last > closes:
        raise PlanError(
            f"Sân chỉ mở cửa {opens.strftime('%H:%M')} - {closes.strftime('%H:%M')}, "
            "bạn chọn khung giờ khác giúp mình nhé."
        )


def check_not_past(booking_date: str, slots: list[Slot], now: datetime) -> None:
    try:
        day = datetime.strptime(booking_date, "%Y-%m-%d").date()
    except ValueError as exc:
        raise PlanError(f"Ngày không hợp lệ: {booking_date!r}") from exc

    if day < now.date():
        raise PlanError("Ngày bạn chọn đã qua rồi.")
    if day == now.date() and slots:
        start = datetime.combine(day, datetime.strptime(slots[0].time_start, "%H:%M:%S").time())
        if start <= now:
            raise PlanError("Khung giờ đó đã qua rồi, bạn chọn giờ muộn hơn nhé.")


# ------------------------------------------------------------------ san con

def _overlaps(slot: Slot, busy_start: str, busy_end: str) -> bool:
    # Hai khoang [a, b) va [c, d) giao nhau khi a < d va c < b.
    return slot.time_start < busy_end and busy_start < slot.time_end


def free_fields(
    all_fields: list[str],
    booked: list[dict],
    booking_date: str,
    slots: list[Slot],
) -> list[str]:
    """Loc ra nhung san con trong CA {slots} trong ngay {booking_date}.

    Day chi la buoc chon giup nguoi dung, khong phai cho giu cho. Trung gio
    van duoc chan lan cuoi o backend luc tao don — hai nguoi cung hoi mot luc
    thi ca hai deu thay trong, nhung chi mot nguoi dat duoc.
    """
    busy: dict[str, list[tuple[str, str]]] = {}
    for row in booked:
        if str(row.get("booking_date", "")) != booking_date:
            continue
        name = row.get("field_id")
        if name:
            busy.setdefault(str(name), []).append(
                (str(row.get("time_start", "")), str(row.get("time_end", "")))
            )

    free = []
    for name in all_fields:
        ranges = busy.get(name, [])
        if not any(_overlaps(slot, start, end) for slot in slots for start, end in ranges):
            free.append(name)
    return free


def weekday_vi(day: Date) -> str:
    names = ["thứ hai", "thứ ba", "thứ tư", "thứ năm", "thứ sáu", "thứ bảy", "chủ nhật"]
    return names[day.weekday()]
