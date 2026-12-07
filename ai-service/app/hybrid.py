"""Hybrid Search (Dense + BM25 + RRF + Metadata Boost + Parent-Child Dedup).

Dung chung cho ca Qdrant retrieval (has_dense=True) lan fallback/catalog search
(has_dense=False) de truy van tieng Viet co dau hoac khong dau deu dat do chinh xac cao.
"""
from __future__ import annotations

import math
import re
from dataclasses import dataclass, field
from typing import Any

from .textnorm import fold

# Danh muc quan/huyen Ha Noi pho bien -> (Ten chuan, khoa khong dau)
_DISTRICTS: tuple[tuple[str, str], ...] = (
    ("Cầu Giấy", "cau giay"),
    ("Nam Từ Liêm", "nam tu liem"),
    ("Bắc Từ Liêm", "bac tu liem"),
    ("Thanh Xuân", "thanh xuan"),
    ("Đống Đa", "dong da"),
    ("Ba Đình", "ba dinh"),
    ("Hoàn Kiếm", "hoan kiem"),
    ("Hai Bà Trưng", "hai ba trung"),
    ("Tây Hồ", "tay ho"),
    ("Long Biên", "long bien"),
    ("Hoàng Mai", "hoang mai"),
    ("Hà Đông", "ha dong"),
    ("Gia Lâm", "gia lam"),
    ("Đông Anh", "dong anh"),
    ("Hoài Đức", "hoai duc"),
    ("Thanh Trì", "thanh tri"),
)

_AMENITY_PATTERNS: dict[str, tuple[str, ...]] = {
    "bai_do_xe": ("bai do xe", "gui xe", "cho de xe", "do xe", "o to", "bai xe"),
    "nha_ve_sinh": ("nha ve sinh", "ve sinh", "wc", "toilet"),
    "mai_che": ("mai che", "trong nha", "indoor", "co mai"),
    "wifi": ("wifi", "wi-fi", "mang"),
    "cang_tin": ("cang tin", "can tin", "nuoc uong", "giai khat", "quan nuoc", "ca phe"),
    "thue_vot": ("thue vot", "thue bong", "cho thue", "dung cu"),
    "den_chieu_sang": ("den chieu sang", "chieu sang", "he thong den", "den led", "anh sang"),
    "phong_tam": ("phong tam", "thay do", "tu do", "locker"),
}

_STOPWORDS = frozenset({
    "san", "pickleball", "cho", "toi", "minh", "ban", "o", "tai", "khu", "vuc",
    "quan", "huyen", "phuong", "duong", "pho", "ha", "noi", "hn", "nao", "co",
    "khong", "duoc", "la", "gi", "bao", "nhieu", "tim", "xem", "muon", "can",
    "hoi", "ve", "cua", "va", "voi", "hay", "tot", "nhat", "gan", "day",
})

_PRICE_HINT_WORDS = ("gia", "bao nhieu", "tien", "bang gia", "chi phi", "re nhat", "dat", "duoi")
_AMENITY_HINT_WORDS = ("tien ich", "dich vu", "gui xe", "do xe", "mai che", "ve sinh", "wc", "wifi", "thue vot", "nuoc uong", "phong tam")


@dataclass(frozen=True)
class QuerySignals:
    district_folded: str | None = None
    amenity_tags: tuple[str, ...] = ()
    max_price_hour: int | None = None
    max_price_30m: int | None = None
    wants_cheapest: bool = False
    wants_top_rated: bool = False
    aspect_hint: str | None = None


def extract_district(text: str | None) -> tuple[str, str]:
    """Trich xuat (ten_chuan, khoa_khong_dau) tu dia chi hoac cau hoi."""
    f = fold(text or "")
    for canonical, folded_key in _DISTRICTS:
        if re.search(rf"\b{re.escape(folded_key)}\b", f):
            return canonical, folded_key
    return "", ""


def extract_amenity_tags(text: str | None) -> list[str]:
    """Chuan hoa chuoi tien ich / dich vu ve danh sach tag co dinh."""
    f = f" {fold(text or '')} "
    tags: list[str] = []
    for tag, keywords in _AMENITY_PATTERNS.items():
        if any(f" {kw} " in f or kw in f for kw in keywords):
            tags.append(tag)
    return tags


def parse_open_hours_minutes(open_hours: str | None) -> tuple[int | None, int | None]:
    """'05:00 - 22:00' -> (300, 1320)."""
    if not open_hours:
        return None, None
    matches = re.findall(r"(\d{1,2}):(\d{2})", open_hours)
    if len(matches) < 2:
        return None, None
    h1, m1 = int(matches[0][0]), int(matches[0][1])
    h2, m2 = int(matches[1][0]), int(matches[1][1])
    return h1 * 60 + m1, h2 * 60 + m2


def _extract_budget_vnd(folded_query: str) -> int | None:
    """Nhan dien muc gia toi da khach nhac toi, vd 'duoi 150k', '< 200.000d'."""
    m = re.search(r"(?:duoi|<=|<|toi da|tam|khoang)\s*(\d+(?:[.,]\d+)?)\s*(k|nghin|ngan|tr|trieu|d|dong)?\b", folded_query)
    if not m:
        return None
    raw_num = m.group(1).replace(",", ".")
    unit = (m.group(2) or "").strip()
    try:
        val = float(raw_num)
    except ValueError:
        return None
    if unit in ("k", "nghin", "ngan") or (not unit and val < 1000):
        val *= 1000
    elif unit in ("tr", "trieu"):
        val *= 1_000_000
    return int(val)


def extract_query_signals(query: str) -> QuerySignals:
    f = fold(query or "")
    _, district_folded = extract_district(f)
    amenity_tags = tuple(extract_amenity_tags(f))
    max_hour = _extract_budget_vnd(f)
    max_30m = max_hour // 2 if max_hour else None
    wants_cheapest = any(w in f for w in ("re nhat", "gia re", "binh dan", "tiet kiem"))
    wants_top_rated = any(w in f for w in ("danh gia cao", "nhieu sao", "tot nhat", "chat luong cao", "uy tin"))

    aspect_hint: str | None = None
    if any(w in f for w in _PRICE_HINT_WORDS) or max_hour is not None:
        aspect_hint = "pricing"
    elif amenity_tags or any(w in f for w in _AMENITY_HINT_WORDS):
        aspect_hint = "amenities"

    return QuerySignals(
        district_folded=district_folded or None,
        amenity_tags=amenity_tags,
        max_price_hour=max_hour,
        max_price_30m=max_30m,
        wants_cheapest=wants_cheapest,
        wants_top_rated=wants_top_rated,
        aspect_hint=aspect_hint,
    )


def tokenize_for_bm25(text: str, *, drop_stopwords: bool = False) -> list[str]:
    words = [w for w in re.findall(r"\w+", fold(text or "")) if len(w) >= 2]
    if drop_stopwords:
        filtered = [w for w in words if w not in _STOPWORDS]
        if filtered:
            words = filtered
    bigrams = [f"{words[i]}_{words[i + 1]}" for i in range(len(words) - 1)]
    return words + bigrams


def bm25_scores(
    query: str,
    docs: list[str],
    *,
    k1: float = 1.5,
    b: float = 0.75,
) -> list[float]:
    if not docs:
        return []
    q_tokens = tokenize_for_bm25(query, drop_stopwords=True)
    if not q_tokens:
        return [0.0] * len(docs)

    doc_tokens = [tokenize_for_bm25(doc) for doc in docs]
    n_docs = len(doc_tokens)
    avgdl = sum(len(t) for t in doc_tokens) / max(n_docs, 1)
    if avgdl == 0:
        return [0.0] * n_docs

    df: dict[str, int] = {}
    for tokens in doc_tokens:
        for tok in set(tokens):
            df[tok] = df.get(tok, 0) + 1

    scores: list[float] = []
    for tokens in doc_tokens:
        dl = len(tokens)
        tf_map: dict[str, int] = {}
        for tok in tokens:
            tf_map[tok] = tf_map.get(tok, 0) + 1

        score = 0.0
        for qt in set(q_tokens):
            tf = tf_map.get(qt, 0)
            if tf == 0:
                continue
            n_qi = df.get(qt, 0)
            idf = math.log(1.0 + (n_docs - n_qi + 0.5) / (n_qi + 0.5))
            denom = tf + k1 * (1.0 - b + b * (dl / avgdl))
            score += idf * ((tf * (k1 + 1.0)) / max(denom, 1e-9))
        scores.append(score)
    return scores


def _searchable_blob(hit: dict[str, Any]) -> str:
    parts = [
        str(hit.get("name") or ""),
        str(hit.get("address") or ""),
        str(hit.get("district") or ""),
        str(hit.get("amenities") or ""),
        " ".join(str(s) for s in (hit.get("service_names") or [])),
        str(hit.get("question") or ""),
        " ".join(str(v) for v in (hit.get("variants") or [])),
        str(hit.get("text") or ""),
    ]
    return " ".join(p for p in parts if p)


def hybrid_rerank(
    query: str,
    candidates: list[dict[str, Any]],
    *,
    limit: int = 5,
    has_dense: bool = True,
    rrf_k: int = 60,
) -> list[dict[str, Any]]:
    """Ket hop Dense rank + BM25 rank (RRF) + Metadata Boost + Parent-Child Dedup."""
    if not candidates:
        return []

    signals = extract_query_signals(query)
    blobs = [_searchable_blob(c) for c in candidates]
    lex_scores = bm25_scores(query, blobs)

    # Xep hang BM25 (1-based; neu lex_score == 0 thi xep cuoi bang)
    lex_order = sorted(range(len(candidates)), key=lambda idx: lex_scores[idx], reverse=True)
    lex_rank = {idx: rank for rank, idx in enumerate(lex_order, start=1)}

    parent_best: dict[str, dict[str, Any]] = {}
    for dense_rank, item in enumerate(candidates, start=1):
        idx = dense_rank - 1
        lex_val = lex_scores[idx]
        score = (1.0 / (rrf_k + dense_rank)) if has_dense else 0.0
        if lex_val > 0:
            score += 1.0 / (rrf_k + lex_rank[idx])
        elif not has_dense:
            score += 0.0

        # Metadata boost
        cand_district = str(item.get("district_folded") or "")
        if not cand_district and item.get("address"):
            _, cand_district = extract_district(str(item["address"]))
        if signals.district_folded:
            if cand_district == signals.district_folded:
                score += 0.018
            elif cand_district:
                score -= 0.008

        cand_tags = set(item.get("amenity_tags") or [])
        if not cand_tags and item.get("amenities"):
            cand_tags = set(extract_amenity_tags(str(item["amenities"])))
        if signals.amenity_tags:
            matched_tags = len(set(signals.amenity_tags) & cand_tags)
            score += 0.012 * matched_tags

        if signals.aspect_hint and item.get("chunk_type") == signals.aspect_hint:
            score += 0.008

        min_p30 = item.get("min_price_30m")
        if signals.max_price_30m and isinstance(min_p30, (int, float)) and min_p30 > 0:
            if min_p30 <= signals.max_price_30m:
                score += 0.010
        if signals.wants_cheapest and isinstance(min_p30, (int, float)) and min_p30 > 0:
            score += max(0.0, 0.008 - (min_p30 / 1_000_000.0) * 0.01)

        rating_avg = item.get("rating_avg")
        if signals.wants_top_rated and isinstance(rating_avg, (int, float)) and rating_avg > 0:
            score += 0.002 * float(rating_avg)

        parent_id = str(item.get("parent_doc_id") or item.get("doc_id") or f"idx:{idx}")
        aspect = str(item.get("chunk_type") or "")

        existing = parent_best.get(parent_id)
        if existing is None or score > existing["_hybrid_score"]:
            merged = dict(item)
            merged["doc_id"] = parent_id
            if item.get("summary_text"):
                merged["text"] = item["summary_text"]
            merged["_hybrid_score"] = score
            merged["score"] = score
            aspects = list(existing.get("matched_aspects", [])) if existing else []
            if aspect and aspect not in aspects:
                aspects.append(aspect)
            if aspects:
                merged["matched_aspects"] = aspects
            parent_best[parent_id] = merged
        elif aspect:
            aspects = existing.setdefault("matched_aspects", [])
            if aspect not in aspects:
                aspects.append(aspect)

    ranked = sorted(parent_best.values(), key=lambda x: x["_hybrid_score"], reverse=True)
    for row in ranked:
        row.pop("_hybrid_score", None)
    return ranked[:limit]
