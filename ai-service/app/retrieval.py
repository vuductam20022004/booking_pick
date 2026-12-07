"""Mot kho vector dung chung cho ca tien trinh va ham dinh dang ngu lieu."""
from __future__ import annotations

from functools import lru_cache
from typing import Any

from .config import Settings, settings as default_settings
from .embeddings import Embedder
from .vectorstore import VectorStore


@lru_cache(maxsize=1)
def get_store(settings: Settings | None = None) -> VectorStore:
    settings = settings or default_settings
    embedder = Embedder(settings.embedding_model, settings.text_normalize)
    return VectorStore(settings.qdrant_url, embedder, settings.collection_prefix)


def _format_money(val: Any) -> str:
    try:
        return f"{int(val):,}".replace(",", ".") + "đ"
    except (TypeError, ValueError):
        return ""


def _format_san_hit(index: int, hit: dict[str, Any]) -> str:
    doc_id = hit.get("parent_doc_id") or hit.get("doc_id") or "?"
    name = hit.get("name")
    if not name:
        return f"[{index}] (id={doc_id})\n{hit.get('text', '')}"

    lines = [f"[{index}] (id={doc_id}) Sân: {name}"]
    address = hit.get("address")
    district = hit.get("district")
    if address:
        lines.append(f"- Địa chỉ: {address}" + (f" (Quận/Huyện: {district})" if district else ""))
    if hit.get("open_hours"):
        lines.append(f"- Giờ mở cửa: {hit['open_hours']}")
    if hit.get("rating_avg") is not None and (hit.get("review_count") or 0) > 0:
        lines.append(f"- Đánh giá: {hit['rating_avg']}/5 sao ({hit['review_count']} lượt)")
    if hit.get("field_count"):
        fields = ", ".join(hit.get("field_names") or [])
        lines.append(f"- Số sân con: {hit['field_count']}" + (f" ({fields})" if fields else ""))
    if hit.get("min_price_30m") is not None and hit.get("max_price_30m") is not None:
        p_min, p_max = int(hit["min_price_30m"]), int(hit["max_price_30m"])
        lines.append(
            f"- Khoảng giá: {_format_money(p_min)} - {_format_money(p_max)}/ô 30 phút "
            f"({_format_money(p_min * 2)} - {_format_money(p_max * 2)}/giờ)"
        )
    if hit.get("amenities"):
        lines.append(f"- Tiện ích: {hit['amenities']}")
    if hit.get("service_names"):
        lines.append(f"- Dịch vụ: {', '.join(hit['service_names'])}")
    summary = hit.get("summary_text") or hit.get("text") or ""
    if summary:
        lines.append(f"- Chi tiết: {summary}")
    return "\n".join(lines)


def format_context(hits: list[dict]) -> str:
    """Dung khoi ngu lieu co cau truc ro rang de dat vao prompt."""
    if not hits:
        return "(khong tim thay tai lieu nao)"
    blocks = []
    for index, hit in enumerate(hits, start=1):
        if hit.get("kind") == "san_profile" or hit.get("san_id") is not None:
            blocks.append(_format_san_hit(index, hit))
        else:
            doc_id = hit.get("parent_doc_id") or hit.get("doc_id") or "?"
            blocks.append(f"[{index}] (id={doc_id})\n{hit.get('text', '')}")
    return "\n\n".join(blocks)
