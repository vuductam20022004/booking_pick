"""Trang thai chay qua do thi."""
from __future__ import annotations

from typing import Any, Literal, TypedDict

from ..tools.schema import ChatLocation, ToolResult

Intent = Literal["faq", "advisory", "booking", "tools"]


class AgentState(TypedDict, total=False):
    # --- dau vao ---
    message: str                  # tin nhan moi nhat cua nguoi dung
    history: list[dict[str, str]] # [{"role": "user"|"assistant", "content": ...}]
    today: str                    # ngay hom nay dang YYYY-MM-DD, do API bom vao
    auth_token: str | None        # Chuyen cho Java de quote/tra lich ca nhan
    location: ChatLocation | None # Toa do client cung cap, khong gui vao prompt
    session_id: str | None        # Dinh danh phien hoi thoai de giu working memory
    memory_summary: str           # Tom tat ngu canh phien do SessionMemoryStore bom vao

    # --- do cac nut dien ---
    intent: Intent
    search_query: str            # Cau hoi day du ngu canh de truy hoi Qdrant
    context: list[dict[str, Any]]  # tai lieu lay ve tu Qdrant
    answer: str                    # cau tra loi gui cho nguoi dung
    proposal: dict[str, Any] | None  # the xac nhan dat san, neu co
    tool: ToolResult              # Ket qua thuc thi nhanh tra cuu
    debug: dict[str, Any]
