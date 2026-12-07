"""Render distances calculated by the Java travel endpoint."""
from __future__ import annotations

from math import ceil, isfinite

from ..clients.booking_api import BookingApiClient, BookingApiError
from .catalog import Clarification, short_text
from .schema import ChatLocation, Vehicle


def court_distance(api: BookingApiClient, club: dict, origin_query: str | None,
                   location: ChatLocation | None, vehicle: Vehicle) -> str:
    if origin_query and origin_query.strip():
        origin = {"origin": origin_query.strip()}
    elif location is not None and (location.lat, location.lng) != (0, 0):
        origin = {"latitude": location.lat, "longitude": location.lng}
    else:
        raise Clarification("Bạn bấm ‘Dùng vị trí’ hoặc cho mình địa chỉ, tên địa điểm xuất phát nhé.")

    result = api.trip_estimate(club["id"], origin, vehicle)
    if not isinstance(result, dict):
        raise BookingApiError("Invalid trip estimate response")
    status = result.get("status")
    if status == "ambiguous_origin":
        suggestions = result.get("suggestions")
        candidates = [short_text(item, 180) for item in suggestions[:3]] if isinstance(suggestions, list) else []
        detail = "\n" + "\n".join(f"- {place}" for place in candidates if place) if candidates else ""
        raise Clarification("Có vài địa điểm trùng tên. Bạn chọn điểm xuất phát hoặc cho mình địa chỉ cụ thể hơn nhé." + detail)
    if status == "origin_not_found":
        raise Clarification("Mình chưa xác định được điểm xuất phát. Bạn gửi GPS hoặc tên địa điểm kèm quận, thành phố nhé.")
    if status == "court_location_missing":
        raise Clarification("Sân này chưa có tọa độ để mình tính quãng đường.")
    if status != "ok":
        raise BookingApiError("No travel estimate available")

    meters = result.get("distanceMeters")
    if type(meters) not in (int, float) or not isfinite(meters) or meters < 0:
        raise BookingApiError("Invalid route distance")
    distance = f"{round(meters)} m" if meters < 1000 else f"{meters / 1000:.1f} km".replace(".", ",")
    name = short_text(club["nameSan"])
    start = short_text(result.get("originLabel"), 180) or "điểm xuất phát của bạn"
    approx = " Điểm đến là vị trí tham khảo của sân." if result.get("destinationApproximate") is True else ""
    mode = result.get("mode")
    if mode == "straight_line":
        return f"Từ {start} đến {name} khoảng {distance} theo đường chim bay. Chưa có dữ liệu tuyến đường.{approx}"
    duration = result.get("durationMillis")
    if mode != "road" or type(duration) not in (int, float) or not isfinite(duration) or duration < 0:
        raise BookingApiError("Invalid route duration")
    vehicle_label = "ô tô" if vehicle == "car" else "xe máy"
    minutes = ceil(duration / 60_000)
    return (f"Từ {start} đến {name} khoảng {distance} theo đường đi {vehicle_label}, "
            f"ước tính {minutes} phút (VietMap).{approx}")
