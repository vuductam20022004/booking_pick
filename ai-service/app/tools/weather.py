"""Forecasts at a court and its requested playing time."""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta
from math import isfinite

import httpx

from ..clients.booking_api import BookingApiClient, BookingApiError
from .catalog import Clarification, short_text
from .schema import ChatLocation, CourtWeather

FORECAST_DAYS = 14
HOUR = timedelta(hours=1)
STORM_CODES = {1087, 1273, 1276, 1279, 1282}


class WeatherUnavailable(RuntimeError):
    pass


@dataclass(frozen=True)
class ForecastClient:
    api_key: str = field(default="", repr=False)

    def hourly(self, lat: float, lng: float, day: date, today: date) -> list[tuple]:
        if not self.api_key:
            raise WeatherUnavailable("WeatherAPI key missing")
        params = {"key": self.api_key, "q": f"{lat},{lng}", "days": (day - today).days + 1,
                  "aqi": "no", "alerts": "no"}
        try:
            response = httpx.get("https://api.weatherapi.com/v1/forecast.json", params=params, timeout=5.0)
            if response.status_code == 403 and response.json().get("error", {}).get("code") == 2009:
                raise Clarification("Gói WeatherAPI hiện chưa trả dự báo cho ngày này. Bạn hỏi lại gần ngày chơi nhé.")
            response.raise_for_status()
            dates = response.json()["forecast"]["forecastday"]
            if not dates:
                raise ValueError("Empty forecast")
            selected = next((row for row in dates if row["date"] == day.isoformat()), None)
            if selected is None:
                raise Clarification("WeatherAPI chưa có dự báo cho ngày này. Bạn hỏi lại gần ngày chơi nhé.")
            hours = []
            for row in selected["hour"]:
                stamp = datetime.fromisoformat(row["time"])
                if stamp.tzinfo is None and stamp.date() == day:
                    hours.append((stamp, row.get("temp_c"), row.get("chance_of_rain"),
                                  row.get("condition", {}).get("code"), row.get("wind_kph"), row.get("will_it_rain")))
            return hours
        except (httpx.HTTPError, ValueError, KeyError, TypeError, AttributeError) as exc:
            raise WeatherUnavailable("WeatherAPI forecast unavailable") from exc


def court_point(row: object) -> tuple[float, float] | None:
    if not isinstance(row, dict):
        return None
    lat, lng = row.get("latitude"), row.get("longitude")
    if (type(lat) in (int, float) and type(lng) in (int, float)
            and -90 <= lat <= 90 and -180 <= lng <= 180 and (lat, lng) != (0, 0)):
        return lat, lng
    return None


def court_weather(api: BookingApiClient, forecast: ForecastClient, club: dict | None,
                  call: CourtWeather, location: ChatLocation | None, now: datetime) -> str:
    begin, finish = _playing_window(call, now)
    approximate = True
    if club:
        try:
            mapped = api.court_location(club["id"])
        except BookingApiError:
            mapped = None
        point = court_point(mapped)
        approximate = bool(mapped.get("approximate")) if point else True
        point = point or court_point(club)
        label = short_text(club["nameSan"])
        if point is None:
            raise Clarification("Sân này chưa có vị trí để mình lấy dự báo thời tiết.")
    elif call.area_query and call.area_query.strip():
        result = api.district_location(call.area_query.strip())
        point = court_point(result)
        if not isinstance(result, dict) or result.get("status") == "unavailable":
            raise WeatherUnavailable("District lookup unavailable")
        if point is None:
            suggestions = result.get("suggestions")
            options = [short_text(value) for value in suggestions[:3]] if isinstance(suggestions, list) else []
            suffix = "\n" + "\n".join(f"- {value}" for value in options if value) if options else ""
            raise Clarification("Bạn cho mình tên quận hoặc huyện cụ thể ở Hà Nội để xem dự báo nhé." + suffix)
        label = short_text(result.get("label")) or call.area_query
    elif location is not None and (location.lat, location.lng) != (0, 0):
        point, label, approximate = (location.lat, location.lng), "vị trí hiện tại", False
    else:
        raise Clarification("Bạn cho mình tên sân, tên quận ở Hà Nội hoặc bấm ‘Dùng vị trí’ để xem dự báo nhé.")
    return forecast_summary(forecast, point, approximate, label, begin, finish, now.date())


def forecast_summary(forecast: ForecastClient, point: tuple[float, float], approximate: bool,
                     court_name: str, begin: datetime, finish: datetime, today: date) -> str:
    hours = forecast.hourly(*point, begin.date(), today)
    samples = [(temp, chance, code, wind, rainy) for stamp, temp, chance, code, wind, rainy in hours
               if stamp < finish and stamp + HOUR > begin]
    temps = [_number(temp) for temp, *_ in samples]
    winds = [_number(wind, minimum=0) for _, _, _, wind, _ in samples]
    chances = [_number(chance, minimum=0, maximum=100) for _, chance, *_ in samples]
    codes = {code for _, _, code, _, _ in samples if type(code) is int}
    predicted_rain = any(rainy == 1 for *_, rainy in samples)
    temps = [value for value in temps if value is not None]
    wind = max((value for value in winds if value is not None), default=None)
    rain = max((value for value in chances if value is not None), default=None)

    details = []
    if temps:
        low, high = round(min(temps)), round(max(temps))
        details.append(f"{low}°C" if low == high else f"{low}–{high}°C")
    if rain is not None:
        details.append(f"xác suất mưa cao nhất {round(rain)}%")
    if codes & STORM_CODES:
        details.append("có khả năng dông")
    elif predicted_rain:
        details.append("có khả năng mưa")
    if wind is not None:
        details.append(f"gió tới {round(wind)} km/h")
    if not details:
        raise WeatherUnavailable("No forecast for the requested time")

    if codes & STORM_CODES:
        advice = "Nếu có dông, hãy chọn sân trong nhà hoặc dời giờ chơi ngoài trời."
    elif (rain is not None and rain >= 50) or predicted_rain or (wind is not None and wind >= 30):
        advice = "Nếu chơi ngoài trời, cân nhắc sân có mái che hoặc chọn khung giờ khác."
    elif temps and max(temps) >= 33:
        advice = "Cân nhắc giờ mát hơn và chuẩn bị nước uống."
    else:
        advice = "Bạn kiểm tra lại dự báo trước khi đi nếu chơi ngoài trời nhé."
    interval = f"{begin:%H:%M}–{finish:%H:%M}" if finish.date() == begin.date() else f"{begin:%H:%M}–24:00"
    area = "khu vực " if approximate else ""
    return (f"Dự báo {area}{court_name} ngày {begin:%d/%m/%Y}, {interval} (WeatherAPI.com): "
            + ", ".join(details) + ". " + advice)


def _playing_window(call: CourtWeather, now: datetime) -> tuple[datetime, datetime]:
    try:
        day = date.fromisoformat(call.date) if call.date else now.date()
        start = time.fromisoformat(call.time_start) if call.time_start else time.min
    except ValueError as exc:
        raise Clarification("Bạn cho mình ngày chơi và giờ hợp lệ để xem dự báo nhé.") from exc
    ahead = (day - now.date()).days
    if ahead < 0:
        raise Clarification("Ngày này đã qua. Mình có thể xem dự báo cho ngày chơi sắp tới.")
    if ahead >= FORECAST_DAYS:
        raise Clarification("Ngày này ngoài phạm vi dự báo 14 ngày. Bạn hỏi lại khi đến gần ngày chơi nhé.")
    begin = datetime.combine(day, start)
    if call.time_start is None:
        return begin, begin + timedelta(days=1)
    finish = begin + timedelta(minutes=call.duration_minutes or 60)
    if finish > datetime.combine(day + timedelta(days=1), time.min):
        raise Clarification("Bạn chọn khung giờ kết thúc trong cùng ngày để mình xem dự báo nhé.")
    return begin, finish


def _number(value: object, *, minimum: float = -100, maximum: float = 500) -> float | None:
    return value if type(value) in (int, float) and minimum <= value <= maximum and isfinite(value) else None
