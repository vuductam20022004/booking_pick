"""Bo nho lam viec theo phien hoi thoai (Session Working Memory).

Giu lai cac thuc the va so thich quan trong (san dang ban, khu vuc, tien ich,
gio choi/thoi luong, ma don vua tao) xuyen suot phien chat ngay ca khi lich su
tin nhan dai vuot qua cua so HISTORY_TURNS. Khong luu toa do GPS hay lich su
dat san ca nhan (bao mat).
"""
from __future__ import annotations

import re
import threading
import time
from collections import OrderedDict
from dataclasses import dataclass, field
from typing import Any

from .hybrid import extract_amenity_tags, extract_district
from .textnorm import fold
from .tools.schema import PRIVATE_HISTORY_PREFIX, PRIVATE_PAYMENT_PREFIX

_AMENITY_LABELS: dict[str, str] = {
    "bai_do_xe": "bãi đỗ xe",
    "nha_ve_sinh": "nhà vệ sinh",
    "mai_che": "mái che",
    "wifi": "wifi",
    "cang_tin": "căng tin/nước uống",
    "thue_vot": "thuê vợt",
    "den_chieu_sang": "đèn chiếu sáng",
    "phong_tam": "phòng tắm/thay đồ",
}


@dataclass
class SessionMemory:
    last_club_name: str | None = None
    last_club_id: int | None = None
    preferred_district: str | None = None
    preferred_amenities: list[str] = field(default_factory=list)
    preferred_time: str | None = None
    preferred_duration: int | None = None
    last_booking_id: int | None = None
    turn_count: int = 0
    updated_at: float = field(default_factory=time.monotonic)


class SessionMemoryStore:
    def __init__(self, *, max_sessions: int = 500, ttl_seconds: float = 7200.0) -> None:
        self._max_sessions = max_sessions
        self._ttl_seconds = ttl_seconds
        self._sessions: OrderedDict[str, SessionMemory] = OrderedDict()
        self._lock = threading.Lock()

    def _evict_expired(self, now: float) -> None:
        expired = [
            sid for sid, mem in self._sessions.items()
            if now - mem.updated_at > self._ttl_seconds
        ]
        for sid in expired:
            self._sessions.pop(sid, None)

    def get_or_build(self, session_id: str | None, history: list[dict[str, str]]) -> SessionMemory:
        now = time.monotonic()
        mem: SessionMemory | None = None
        if session_id:
            with self._lock:
                self._evict_expired(now)
                existing = self._sessions.get(session_id)
                if existing is not None:
                    self._sessions.move_to_end(session_id)
                    mem = SessionMemory(
                        last_club_name=existing.last_club_name,
                        last_club_id=existing.last_club_id,
                        preferred_district=existing.preferred_district,
                        preferred_amenities=list(existing.preferred_amenities),
                        preferred_time=existing.preferred_time,
                        preferred_duration=existing.preferred_duration,
                        last_booking_id=existing.last_booking_id,
                        turn_count=existing.turn_count,
                        updated_at=existing.updated_at,
                    )
        if mem is None:
            mem = SessionMemory()

        # Bo sung tin hieu tu lich su hoi thoai neu chua co trong bo nho phien.
        for item in history or []:
            content = str(item.get("content") or "")
            if not content:
                continue
            if item.get("role") == "assistant" and content.lstrip().startswith(
                (PRIVATE_HISTORY_PREFIX, PRIVATE_PAYMENT_PREFIX)
            ):
                continue
            self._absorb_text(mem, content)
        return mem

    def update(
        self,
        session_id: str | None,
        *,
        message: str,
        answer: str,
        context: list[dict[str, Any]] | None = None,
        proposal: dict[str, Any] | None = None,
    ) -> SessionMemory:
        now = time.monotonic()
        if not session_id:
            mem = SessionMemory()
            self._apply_turn(mem, message=message, answer=answer, context=context, proposal=proposal)
            return mem

        with self._lock:
            self._evict_expired(now)
            mem = self._sessions.get(session_id)
            if mem is None:
                mem = SessionMemory()
            self._apply_turn(mem, message=message, answer=answer, context=context, proposal=proposal)
            mem.turn_count += 1
            mem.updated_at = now
            self._sessions[session_id] = mem
            self._sessions.move_to_end(session_id)
            while len(self._sessions) > self._max_sessions:
                self._sessions.popitem(last=False)
            return mem

    def _apply_turn(
        self,
        mem: SessionMemory,
        *,
        message: str,
        answer: str,
        context: list[dict[str, Any]] | None,
        proposal: dict[str, Any] | None,
    ) -> None:
        self._absorb_text(mem, message)
        if not answer.lstrip().startswith((PRIVATE_HISTORY_PREFIX, PRIVATE_PAYMENT_PREFIX)):
            self._absorb_text(mem, answer)
        if context and len(context) == 1 and context[0].get("name"):
            mem.last_club_name = str(context[0]["name"])
            if context[0].get("san_id") is not None:
                mem.last_club_id = int(context[0]["san_id"])
        if isinstance(proposal, dict):
            if proposal.get("clubName"):
                mem.last_club_name = str(proposal["clubName"])
            if proposal.get("clubId") is not None:
                mem.last_club_id = int(proposal["clubId"])
            details = proposal.get("details")
            if isinstance(details, list) and details and details[0].get("timeStart"):
                mem.preferred_time = str(details[0]["timeStart"])[:5]
                mem.preferred_duration = len(details) * 30

    def _absorb_text(self, mem: SessionMemory, text: str) -> None:
        district, _ = extract_district(text)
        if district:
            mem.preferred_district = district

        for tag in extract_amenity_tags(text):
            if tag not in mem.preferred_amenities:
                mem.preferred_amenities.append(tag)

        # Nhan dien gio HH:MM hoac 19h30 / 19h
        m_time = re.search(r"\b(\d{1,2})[:h](\d{2})?\b", fold(text))
        if m_time:
            hour = int(m_time.group(1))
            minute = int(m_time.group(2) or 0)
            if 5 <= hour <= 23 and minute in (0, 30):
                mem.preferred_time = f"{hour:02d}:{minute:02d}"

        # Nhan dien ma don (vd "don #42", "ma don 42")
        m_booking = re.search(r"(?:don|ma don|booking)\s*#?\s*(\d{1,8})\b", fold(text))
        if m_booking:
            mem.last_booking_id = int(m_booking.group(1))


def format_memory_block(mem: SessionMemory) -> str:
    parts: list[str] = []
    if mem.last_club_name:
        parts.append(f"Sân đang quan tâm: {mem.last_club_name}")
    if mem.preferred_district:
        parts.append(f"Khu vực ưu tiên: {mem.preferred_district}")
    if mem.preferred_amenities:
        labels = [_AMENITY_LABELS.get(t, t) for t in mem.preferred_amenities[:4]]
        parts.append(f"Tiện ích cần: {', '.join(labels)}")
    if mem.preferred_time:
        t_str = mem.preferred_time
        if mem.preferred_duration:
            t_str += f" ({mem.preferred_duration} phút)"
        parts.append(f"Khung giờ quen: {t_str}")
    if mem.last_booking_id:
        parts.append(f"Mã đơn gần nhất: #{mem.last_booking_id}")
    if not parts:
        return ""
    return "Ngữ cảnh phiên đã ghi nhận: " + " | ".join(parts) + "."
