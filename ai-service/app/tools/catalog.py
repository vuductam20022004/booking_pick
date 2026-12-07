"""Resolve real clubs and render public catalog data from Java."""
from __future__ import annotations

import re
from decimal import Decimal, InvalidOperation
from urllib.parse import urlsplit

from ..clients.booking_api import BookingApiClient, BookingApiError
from ..hybrid import extract_amenity_tags, extract_district, extract_query_signals
from ..textnorm import fold
from .schema import ChatLocation, FindCourts

MAX_ROWS = 5
_STOPWORDS = frozenset({
    "san", "pickleball", "o", "tai", "quan", "huyen", "phuong", "khu", "vuc",
    "gan", "cho", "toi", "minh", "xem", "tim", "cua", "co", "duoc", "khong",
    "ha", "noi", "hn", "nao", "gi", "nhe", "a",
})


class Clarification(ValueError):
    """The user needs to supply or disambiguate a tool parameter."""


def rows(payload: object) -> list[dict]:
    if not isinstance(payload, list) or any(not isinstance(row, dict) for row in payload):
        raise BookingApiError("Unexpected Java list response")
    return payload


def short_text(value: object, limit: int = 120) -> str:
    if not isinstance(value, str):
        return ""
    text = " ".join(value.split())
    return text if len(text) <= limit else text[:limit - 1] + "…"


def _search_key(value: str) -> str:
    return " ".join(re.findall(r"\w+", fold(value)))


def _matches(query: str, value: object) -> bool:
    key = _search_key(value) if isinstance(value, str) else ""
    return bool(query) and f" {query} " in f" {key} "


def _clubs(api: BookingApiClient, location: ChatLocation | None = None) -> list[dict]:
    payload = api.list_clubs(
        lat=location.lat, lng=location.lng, radius_km=location.radius_km
    ) if location else api.list_clubs()
    return [row for row in rows(payload) if type(row.get("id")) is int and row["id"] > 0
            and short_text(row.get("nameSan"))]


def _meaningful_tokens(value: str) -> set[str]:
    words = [w for w in re.findall(r"\w+", fold(value)) if len(w) >= 2]
    filtered = [w for w in words if w not in _STOPWORDS]
    return set(filtered or words)


def _score_club(raw_query: str, club: dict) -> float:
    query = _search_key(raw_query)
    if not query:
        return 0.0
    name = str(club.get("nameSan") or "")
    address = str(club.get("diaChi") or "")
    amenities = str(club.get("tienIch") or "")
    name_key = _search_key(name)
    addr_key = _search_key(address)

    if name_key == query:
        return 100.0

    score = 0.0
    if f" {query} " in f" {name_key} ":
        score += 50.0
    elif f" {query} " in f" {addr_key} ":
        score += 35.0

    q_tokens = _meaningful_tokens(raw_query)
    if q_tokens:
        name_tokens = _meaningful_tokens(name)
        addr_tokens = _meaningful_tokens(address)
        amen_tokens = _meaningful_tokens(amenities)
        score += 3.0 * len(q_tokens & name_tokens)
        score += 2.0 * len(q_tokens & addr_tokens)
        score += 1.5 * len(q_tokens & amen_tokens)

    signals = extract_query_signals(raw_query)
    if signals.district_folded:
        _, club_district = extract_district(address)
        if club_district == signals.district_folded:
            score += 4.0
    if signals.amenity_tags:
        club_tags = set(extract_amenity_tags(f"{amenities} {club.get('chuThich') or ''}"))
        score += 2.5 * len(set(signals.amenity_tags) & club_tags)

    return score


def _club_line(club: dict) -> str:
    name = short_text(club["nameSan"])
    address = short_text(club.get("diaChi"))
    return f"{name} · {address}" if address else name


def find_courts(api: BookingApiClient, call: FindCourts, location: ChatLocation | None) -> str:
    raw_query = (call.query or "").strip()
    query = _search_key(raw_query)
    if call.nearby and location is None and not query:
        raise Clarification("Bạn bấm ‘Dùng vị trí’ trong khung chat rồi gửi lại, hoặc cho mình biết khu vực cần tìm nhé.")

    use_location = location if call.nearby else None
    clubs = _clubs(api, use_location)
    if query:
        scored = [(club, _score_club(raw_query, club)) for club in clubs]
        scored = [pair for pair in scored if pair[1] > 0]
        if not use_location:
            scored.sort(key=lambda pair: pair[1], reverse=True)
        clubs = [club for club, _ in scored]

    if use_location:
        clubs = [club for club in clubs if club.get("khoangCachKm") is not None]
    if not clubs:
        return "Mình chưa tìm thấy sân phù hợp với khu vực hoặc tiêu chí bạn đưa ra."

    lines = []
    for club in clubs[:MAX_ROWS]:
        line = _club_line(club)
        distance = club.get("khoangCachKm")
        if use_location and type(distance) in (float, int):
            line += f" · {distance:g} km"
        if hours := short_text(club.get("gioMoCua")):
            line += f" · mở {hours}"
        avg = club.get("diemTrungBinh")
        reviews = club.get("soLuotDanhGia")
        if type(avg) in (int, float) and avg > 0 and type(reviews) is int and reviews > 0:
            line += f" · {avg:g}★ ({reviews})"
        if amen := short_text(club.get("tienIch"), 60):
            line += f" · {amen}"
        lines.append(f"- {line}")
    return f"Mình tìm thấy {len(clubs)} sân, hiển thị {len(lines)} sân:\n" + "\n".join(lines)


def resolve_club(api: BookingApiClient, name: str | None) -> dict:
    raw_query = (name or "").strip()
    query = _search_key(raw_query)
    if not query:
        raise Clarification("Bạn muốn xem thông tin của sân nào?")

    clubs = _clubs(api)
    exact = [club for club in clubs if _search_key(club["nameSan"]) == query]
    if exact:
        return exact[0]

    substr_matches = [
        club for club in clubs
        if _matches(query, club.get("nameSan")) or _matches(query, club.get("diaChi"))
    ]
    if len(substr_matches) == 1:
        return substr_matches[0]
    if len(substr_matches) > 1:
        candidates = "\n".join(f"- {_club_line(club)}" for club in substr_matches[:MAX_ROWS])
        raise Clarification(f"Mình thấy nhiều sân phù hợp. Bạn muốn xem sân nào?\n{candidates}")

    scored = sorted(
        ((club, _score_club(raw_query, club)) for club in clubs),
        key=lambda pair: pair[1],
        reverse=True,
    )
    scored = [pair for pair in scored if pair[1] >= 2.0]
    if not scored:
        raise Clarification("Mình chưa thấy sân khớp với tên đó. Bạn gửi tên hoặc địa chỉ cụ thể hơn nhé.")
    if len(scored) == 1 or scored[0][1] >= scored[1][1] * 1.6:
        return scored[0][0]
    candidates = "\n".join(f"- {_club_line(club)}" for club, _ in scored[:MAX_ROWS])
    raise Clarification(f"Mình thấy nhiều sân phù hợp. Bạn muốn xem sân nào?\n{candidates}")


def court_by_id(api: BookingApiClient, club_id: int) -> dict:
    return next((row for row in _clubs(api) if row["id"] == club_id), {})


def court_profile(club: dict) -> dict[str, str]:
    profile = {key: value for key, source in (("address", "diaChi"), ("openHours", "gioMoCua"),
                                               ("amenities", "tienIch"))
               if (value := short_text(club.get(source), 240))}
    image = club.get("images")
    if isinstance(image, str) and 0 < len(image.strip()) <= 2048:
        try:
            url = urlsplit(image.strip())
            if url.scheme in ("http", "https") and url.hostname and url.username is None:
                profile["imageUrl"] = image.strip()
        except ValueError:
            pass
    return profile


def _format_price(value: object) -> str:
    try:
        price = Decimal(str(value))
        if not price.is_finite() or price < 0:
            return ""
        formatted = f"{price:,.0f}" if price == price.to_integral_value() else f"{price:,.2f}"
        return formatted.translate(str.maketrans(",.", ".,")) + " đ"
    except InvalidOperation:
        return ""


def court_prices(api: BookingApiClient, club: dict) -> str:
    bands = set()
    for row in rows(api.field_prices(club["id"])):
        field, span = short_text(row.get("nameField")), short_text(row.get("timeRange"))
        if field and span and (price := _format_price(row.get("price"))):
            bands.add((field, span, price))
    name = short_text(club["nameSan"])
    if not bands:
        return f"Mình chưa thấy bảng giá của {name}."
    visible = sorted(bands)[:12]
    lines = "\n".join(f"- {field} · {span}: {price}/ô 30 phút" for field, span, price in visible)
    return f"Bảng giá {name} ({len(visible)}/{len(bands)} dòng):\n{lines}"


def court_reviews(api: BookingApiClient, club: dict) -> str:
    reviews = rows(api.court_reviews(club["id"]))
    name = short_text(club["nameSan"])
    if not reviews:
        return f"{name} chưa có đánh giá."
    lines = []
    for review in reviews[:MAX_ROWS]:
        rating = review.get("rating")
        score = f"{rating:g}/5" if type(rating) in (int, float) and 1 <= rating <= 5 else "Đánh giá"
        comment = short_text(review.get("comment"), 220)
        lines.append(f"- {score} · {comment}" if comment else f"- {score}")
    return f"{name} có {len(reviews)} đánh giá. Một số nhận xét:\n" + "\n".join(lines)


def court_services(api: BookingApiClient, club: dict) -> str:
    name = short_text(club["nameSan"])
    menu = []
    for item in rows(api.court_services(club["id"])):
        label = short_text(item.get("name"))
        unit = short_text(item.get("unit"), 40)
        category = short_text(item.get("category"), 60)
        price = _format_price(item.get("unitPrice"))
        if label and price:
            title = f"{category} · {label}" if category else label
            menu.append(f"- {title}: {price}" + (f"/{unit}" if unit else ""))
    if not menu:
        return f"{name} chưa có dịch vụ đi kèm được niêm yết."
    visible = menu[:10]
    return f"Dịch vụ tại {name} ({len(visible)}/{len(menu)} món):\n" + "\n".join(visible)
