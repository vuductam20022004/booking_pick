"""Doc du lieu nguon va bien thanh tai lieu de nhung theo Parent-Child Aspect Chunking.

Hai bo suu tap:
  - faq        : tu data/faq.yaml, do nguoi viet, it thay doi.
  - san_profile: sinh tu SQL Server; moi san duoc tach thanh cac aspect chunk
                 (overview, amenities, pricing) cung tro ve parent_doc_id = "san:{id}"
                 va mang summary_text day du de Hybrid Search rerank chinh xac.
"""
from __future__ import annotations

from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import pyodbc
import yaml

from ..config import Settings
from ..hybrid import extract_amenity_tags, extract_district, parse_open_hours_minutes
from ..textnorm import fold, strip_diacritics
from ..vectorstore import Document

DATA_DIR = Path(__file__).resolve().parent.parent.parent / "data"


# --------------------------------------------------------------------- FAQ

def load_faq(normalize: str = "none", path: Path | None = None) -> list[Document]:
    path = path or DATA_DIR / "faq.yaml"
    raw: list[dict[str, Any]] = yaml.safe_load(path.read_text(encoding="utf-8"))

    docs: list[Document] = []
    for item in raw:
        question = item["question"].strip()
        variants = [v.strip() for v in item.get("variants", [])]
        answer = " ".join(item["answer"].split())
        topic = str(item.get("topic") or "").strip()

        parts = [question, *variants, answer]
        if normalize == "augment":
            parts.extend(strip_diacritics(t) for t in (question, *variants))
        doc_id = f"faq:{item['id']}"
        docs.append(
            Document(
                doc_id=doc_id,
                text="\n".join(parts),
                payload={
                    "kind": "faq",
                    "parent_doc_id": doc_id,
                    "chunk_type": "faq",
                    "topic": topic,
                    "question": question,
                    "variants": variants,
                    "answer": answer,
                    "tags": [t for t in (topic, *extract_amenity_tags(f"{question} {answer}")) if t],
                },
            )
        )
    return docs


# ------------------------------------------------------------- ho so san

_SAN_SQL = """
SELECT s.id,
       s.nameSan,
       s.diaChi,
       s.gioMoCua,
       s.tienIch,
       s.chuThich,
       s.hotline,
       s.latitude,
       s.longitude,
       AVG(CAST(dg.soSao AS FLOAT)) AS rating_avg,
       COUNT(dg.id) AS review_count
FROM san s
LEFT JOIN danhGia dg ON dg.san_id = s.id
WHERE s.nameSan IS NOT NULL AND s.status = 1
GROUP BY s.id, s.nameSan, s.diaChi, s.gioMoCua, s.tienIch, s.chuThich, s.hotline, s.latitude, s.longitude
ORDER BY s.id
"""

_SAN_SQL_FALLBACK = """
SELECT s.id, s.nameSan, s.diaChi, s.gioMoCua, s.tienIch, s.chuThich,
       NULL AS hotline, s.latitude, s.longitude,
       AVG(CAST(dg.soSao AS FLOAT)) AS rating_avg, COUNT(dg.id) AS review_count
FROM san s
LEFT JOIN danhGia dg ON dg.san_id = s.id
WHERE s.nameSan IS NOT NULL AND s.status = 1
GROUP BY s.id, s.nameSan, s.diaChi, s.gioMoCua, s.tienIch, s.chuThich, s.latitude, s.longitude
ORDER BY s.id
"""

_PRICE_SQL = """
SELECT sf.sanId, f.fieldName, ts.timeRange, ts.price
FROM sanField sf
JOIN field f ON f.fieldId = sf.fieldId
JOIN timeSlot ts ON ts.sanFieldId = sf.sanFieldId
ORDER BY sf.sanId, f.fieldName, ts.timeRange
"""

_SERVICE_SQL = """
SELECT club_id, name, category, unit, unit_price
FROM court_addon
WHERE active = 1
ORDER BY club_id, category, name
"""


def _money(value: Any) -> str:
    return f"{int(value):,}".replace(",", ".") + "đ"


def _price_sentences(rows: list[tuple[str, str, Any]]) -> tuple[list[str], dict[str, Any]]:
    """Gop gia theo khung gio: moi dong trong timeSlot la don gia cho 1 o 30 phut."""
    by_range: dict[str, dict[int, list[str]]] = {}
    for field_name, time_range, price in rows:
        by_range.setdefault(time_range, {}).setdefault(int(price), []).append(field_name)

    sentences: list[str] = []
    table: dict[str, Any] = {}
    for time_range in sorted(by_range):
        groups = by_range[time_range]
        chunks = [
            f"{_money(price)}/ô 30 phút ({_money(price * 2)}/giờ) cho sân {', '.join(sorted(fields))}"
            for price, fields in sorted(groups.items())
        ]
        sentences.append(f"Khung giờ {time_range}: " + "; ".join(chunks) + ".")
        table[time_range] = {str(p): sorted(f) for p, f in sorted(groups.items())}

    all_prices = [int(p) for _, _, p in rows]
    if all_prices:
        min_30m, max_30m = min(all_prices), max(all_prices)
        sentences.append(
            f"Giá dao động từ {_money(min_30m)} đến {_money(max_30m)}/ô 30 phút "
            f"(tương đương {_money(min_30m * 2)} - {_money(max_30m * 2)}/giờ)."
        )
    return sentences, table


def _maybe_augment(text: str, normalize: str) -> str:
    if normalize == "augment":
        return text + "\n" + strip_diacritics(text)
    return text


def load_san_profiles(settings: Settings, normalize: str = "none") -> list[Document]:
    with pyodbc.connect(settings.mssql_conn_str) as conn:
        cur = conn.cursor()
        try:
            sans = cur.execute(_SAN_SQL).fetchall()
        except pyodbc.Error:
            sans = cur.execute(_SAN_SQL_FALLBACK).fetchall()
        prices = cur.execute(_PRICE_SQL).fetchall()
        try:
            services = cur.execute(_SERVICE_SQL).fetchall()
        except pyodbc.Error:
            services = []

    prices_by_san: dict[int, list[tuple[str, str, Any]]] = {}
    for san_id, field_name, time_range, price in prices:
        prices_by_san.setdefault(int(san_id), []).append((field_name, time_range, price))

    services_by_san: dict[int, list[tuple[str, str, str, int]]] = {}
    for club_id, svc_name, category, unit, unit_price in services:
        if club_id is not None and svc_name:
            services_by_san.setdefault(int(club_id), []).append(
                (str(svc_name), str(category or ""), str(unit or ""), int(unit_price or 0))
            )

    updated_at = datetime.now(timezone.utc).isoformat()
    docs: list[Document] = []

    for row in sans:
        san_id = int(row[0])
        name = str(row[1] or "").strip()
        address = str(row[2] or "").strip()
        open_hours = str(row[3] or "").strip()
        amenities = str(row[4] or "").strip()
        note = str(row[5] or "").strip()
        hotline = str(row[6] or "").strip()
        lat = float(row[7]) if row[7] is not None else None
        lng = float(row[8]) if row[8] is not None else None
        rating_avg = round(float(row[9]), 2) if row[9] is not None else None
        review_count = int(row[10] or 0)

        district, district_folded = extract_district(address)
        open_min, close_min = parse_open_hours_minutes(open_hours)

        price_rows = prices_by_san.get(san_id, [])
        price_sentences, price_table = _price_sentences(price_rows)
        all_prices = [int(p) for _, _, p in price_rows]
        min_30m = min(all_prices) if all_prices else None
        max_30m = max(all_prices) if all_prices else None
        field_names = sorted({str(f) for f, _, _ in price_rows if f})

        svc_rows = services_by_san.get(san_id, [])
        service_names = [s[0] for s in svc_rows]
        svc_phrases = [
            f"{s_name} ({_money(s_price)}" + (f"/{s_unit}" if s_unit else "") + ")"
            for s_name, _, s_unit, s_price in svc_rows
        ]
        amenity_tags = extract_amenity_tags(" ".join([amenities, note, *service_names]))

        overview_parts = [f"Sân {name}."]
        if district:
            overview_parts.append(f"Khu vực: {district}.")
        if address:
            overview_parts.append(f"Địa chỉ: {address}.")
        if open_hours:
            overview_parts.append(f"Giờ mở cửa: {open_hours}.")
        if field_names:
            overview_parts.append(f"Có {len(field_names)} sân con ({', '.join(field_names)}).")
        if hotline:
            overview_parts.append(f"Hotline: {hotline}.")
        if rating_avg is not None and review_count > 0:
            overview_parts.append(f"Đánh giá trung bình {rating_avg}/5 sao ({review_count} lượt).")
        if note:
            overview_parts.append(f"Mô tả: {note}.")

        amenities_parts = [f"Sân {name} ({district or address})."]
        if amenities:
            amenities_parts.append(f"Tiện ích nổi bật: {amenities}.")
        if svc_phrases:
            amenities_parts.append(f"Dịch vụ đi kèm: {', '.join(svc_phrases)}.")
        if note:
            amenities_parts.append(f"Ghi chú: {note}.")

        pricing_parts = [f"Bảng giá sân {name} ({district or address})."]
        if open_hours:
            pricing_parts.append(f"Giờ mở cửa: {open_hours}.")
        if price_sentences:
            pricing_parts.extend(price_sentences)
        else:
            pricing_parts.append("Chưa có bảng giá chi tiết theo khung giờ.")

        summary_parts = list(overview_parts)
        if amenities:
            summary_parts.append(f"Tiện ích: {amenities}.")
        if svc_phrases:
            summary_parts.append(f"Dịch vụ: {', '.join(svc_phrases)}.")
        summary_parts.extend(price_sentences)
        summary_text = " ".join(summary_parts)

        parent_doc_id = f"san:{san_id}"
        base_payload: dict[str, Any] = {
            "kind": "san_profile",
            "san_id": san_id,
            "parent_doc_id": parent_doc_id,
            "name": name,
            "name_folded": fold(name),
            "address": address,
            "district": district,
            "district_folded": district_folded,
            "hotline": hotline,
            "lat": lat,
            "lng": lng,
            "open_hours": open_hours,
            "open_minute": open_min,
            "close_minute": close_min,
            "amenities": amenities,
            "amenity_tags": amenity_tags,
            "service_names": service_names,
            "field_names": field_names,
            "field_count": len(field_names),
            "min_price_30m": min_30m,
            "max_price_30m": max_30m,
            "min_price_hour": min_30m * 2 if min_30m is not None else None,
            "max_price_hour": max_30m * 2 if max_30m is not None else None,
            "price_table": price_table,
            "rating_avg": rating_avg,
            "review_count": review_count,
            "summary_text": summary_text,
            "updated_at": updated_at,
        }

        chunks: list[tuple[str, str]] = [
            ("overview", " ".join(overview_parts)),
            ("amenities", " ".join(amenities_parts)),
        ]
        if price_rows:
            chunks.append(("pricing", " ".join(pricing_parts)))

        for chunk_type, raw_text in chunks:
            docs.append(
                Document(
                    doc_id=f"{parent_doc_id}:{chunk_type}",
                    text=_maybe_augment(raw_text, normalize),
                    payload={**base_payload, "chunk_type": chunk_type},
                )
            )
    return docs
