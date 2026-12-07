"""Ban gia cua LLM — de chay va kiem thu do thi khi chua co API key.

Khong phai do choi: toan bo phan dieu huong, rang buoc va xu ly loi cua agent
deu kiem duoc bang ban nay, chay trong mot phan nghin giay va khong ton tien.
Chi phan "cau chu co muot khong" la can model that.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Callable, Sequence

from .base import LLMError, Message

# Mot kich ban: nhan (task, messages) va tra ve chuoi, hoac nem LLMError.
Script = Callable[[str, Sequence[Message]], str]


def _last_user(messages: Sequence[Message]) -> str:
    for message in reversed(messages):
        if message.role == "user":
            return message.content
    return ""


def default_script(task: str, messages: Sequence[Message]) -> str:
    text = _last_user(messages).lower()

    if task == "router":
        if any(k in text for k in ("đặt", "dat san", "book", "giữ chỗ")):
            return '{"intent": "booking"}'
        if any(k in text for k in ("sân nào", "san nao", "gợi ý", "goi y", "nên chọn")):
            return '{"intent": "advisory"}'
        return '{"intent": "faq"}'

    if task == "extract_booking":
        return '{"missing": ["ngay", "gio"], "club_name": null, "date": null, "slots": []}'

    # faq / advisory: tra loi bang chinh ngu lieu duoc dua vao, de bai kiem
    # thu van kiem duoc rang nut co truyen ngu lieu xuong hay khong.
    context = next((m.content for m in messages if m.role == "system"), "")
    return f"[ban gia] da nhan {len(context)} ky tu ngu lieu cho cau: {_last_user(messages)}"


@dataclass
class FakeProvider:
    """Tra loi theo kich ban. `queue` neu co se duoc dung truoc."""

    name: str = "fake"
    script: Script = default_script
    queue: list[str] = field(default_factory=list)
    calls: list[tuple[str, list[Message]]] = field(default_factory=list)
    fail_with: LLMError | None = None

    def complete(
        self,
        messages: Sequence[Message],
        *,
        task: str = "",
        temperature: float = 0.2,
        max_tokens: int = 1024,
    ) -> str:
        self.calls.append((task, list(messages)))
        if self.fail_with is not None:
            raise self.fail_with
        if self.queue:
            return self.queue.pop(0)
        return self.script(task, messages)
