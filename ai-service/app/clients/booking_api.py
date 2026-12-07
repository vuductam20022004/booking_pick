"""Client goi backend Java.

Pham vi co y rat hep: **chi doc**. AI service hoi gia va hoi khung gio da ban,
roi de nghi; viec tao don do app Flutter goi `POST /api/bookings` sau khi
nguoi dung bam xac nhan.

Lam vay vi ba ly do, theo thu tu quan trong:
  1. Mot cau chat khong bao gio tao duoc don. Du model co bi dan du den may,
     no cung khong co duong nao ghi vao CSDL.
  2. Chi co MOT duong tao don trong he thong, dung lai khoa chong trung va
     logic kiem tra trung gio da co san.
  3. AI service chuyen token cho Java khi hoi gia hoac doc lich cua chinh nguoi dung.
"""
from __future__ import annotations

import threading
import time
from dataclasses import dataclass, field
from typing import Any

import httpx


class BookingApiError(RuntimeError):
    def __init__(self, message: str, status_code: int | None = None):
        super().__init__(message)
        self.status_code = status_code


@dataclass
class BookingApiClient:
    base_url: str
    timeout_seconds: float = 10.0
    clubs_cache_ttl_seconds: float = 30.0
    _clubs_cache: tuple[float, list[dict[str, Any]]] | None = field(default=None, init=False, repr=False)
    _cache_lock: threading.Lock = field(default_factory=threading.Lock, init=False, repr=False)

    def _get(self, path: str, token: str | None = None, **params: Any) -> Any:
        return self._request("GET", path, token=token, params=params or None)

    def _request(
        self,
        method: str,
        path: str,
        *,
        token: str | None = None,
        params: dict[str, Any] | None = None,
        json_body: Any = None,
    ) -> Any:
        headers = {"Accept": "application/json"}
        if token:
            headers["Authorization"] = token if token.startswith("Bearer ") else f"Bearer {token}"

        try:
            response = httpx.request(
                method,
                f"{self.base_url.rstrip('/')}{path}",
                headers=headers,
                params=params,
                json=json_body,
                timeout=self.timeout_seconds,
            )
        except httpx.HTTPError as exc:
            raise BookingApiError(f"Khong goi duoc {path}") from exc

        if response.status_code == 401:
            raise BookingApiError("Phien dang nhap het han hoac thieu token", 401)
        if response.status_code >= 400:
            raise BookingApiError(f"{path} tra HTTP {response.status_code}", response.status_code)

        try:
            return response.json()
        except ValueError as exc:
            raise BookingApiError(f"{path} tra ve khong phai JSON") from exc

    # ------------------------------------------------------------- doc

    def list_clubs(self, *, lat: float | None = None, lng: float | None = None,
                   radius_km: float | None = None) -> list[dict[str, Any]]:
        params = {key: value for key, value in (("lat", lat), ("lng", lng), ("banKinhKm", radius_km))
                  if value is not None}
        if not params and self.clubs_cache_ttl_seconds > 0:
            now = time.monotonic()
            with self._cache_lock:
                if self._clubs_cache is not None:
                    cached_at, cached_rows = self._clubs_cache
                    if now - cached_at < self.clubs_cache_ttl_seconds:
                        return list(cached_rows)
            clubs = self._get("/api/sans")
            if isinstance(clubs, list):
                with self._cache_lock:
                    self._clubs_cache = (time.monotonic(), list(clubs))
            return clubs
        return self._get("/api/sans", **params)

    def court_reviews(self, club_id: int) -> list[dict[str, Any]]:
        return self._get(f"/api/reviews/{club_id}")

    def court_services(self, club_id: int) -> list[dict[str, Any]]:
        return self._get(f"/api/sans/{club_id}/services")

    def court_location(self, club_id: int) -> dict[str, Any]:
        return self._get(f"/api/sans/{club_id}/map")

    def district_location(self, district: str) -> dict[str, Any]:
        return self._request("POST", "/api/sans/weather-location", json_body={"district": district})

    def trip_estimate(self, club_id: int, origin: dict[str, Any], vehicle: str) -> dict[str, Any]:
        return self._request("POST", f"/api/sans/{club_id}/trip-estimate",
                             json_body={**origin, "vehicle": vehicle})

    def available_games(self, token: str, page: int) -> list[dict[str, Any]]:
        return self._get("/api/community/games", token=token, available="true", page=page)

    def my_bookings(self, token: str) -> list[dict[str, Any]]:
        return self._get("/api/bookings/booked-user", token=token)

    def booking_payment(self, booking_id: int, token: str) -> dict[str, Any]:
        return self._get(f"/api/payment/bookings/{booking_id}", token=token)

    def verify_user_session(self, token: str) -> None:
        profile = self._get("/api/users/profile", token=token)
        if not isinstance(profile, dict) or type(profile.get("id")) is not int or profile["id"] <= 0:
            raise BookingApiError("Unexpected Java user profile response")

    def field_prices(self, club_id: int) -> list[dict[str, Any]]:
        return self._get(f"/api/fields/{club_id}/prices")

    def booked_fields(self, club_id: int) -> list[dict[str, Any]]:
        return self._get("/api/bookings/booked-fields", clubId=club_id)

    def recurring_quote(self, request: dict[str, Any], token: str) -> dict[str, Any]:
        return self._request("POST", "/api/bookings/recurring/quote", token=token, json_body=request)

    def quote(
        self,
        club_id: int,
        booking_date: str,
        details: list[dict[str, Any]],
        token: str,
    ) -> dict[str, Any]:
        """Hoi gia — **nguon su that duy nhat ve so tien**.

        Agent khong duoc tu cong gia tu bang gia: server da co san logic nay
        va day la cho duy nhat tinh dung khi bang gia doi.
        """
        return self._request(
            "POST",
            "/api/bookings/quote",
            token=token,
            json_body={
                "clubId": club_id,
                "bookingDate": booking_date,
                "details": details,
            },
        )
