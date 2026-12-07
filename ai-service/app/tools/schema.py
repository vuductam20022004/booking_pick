"""Schemas for the bounded tool branch and its chat metadata."""
from __future__ import annotations

from typing import Annotated, Literal

from pydantic import BaseModel, BeforeValidator, ConfigDict, Field, TypeAdapter

ToolName = Literal[
    "find_courts", "court_prices", "court_reviews", "court_availability", "my_bookings",
    "court_services", "find_community_games", "court_weather", "court_distance",
    "booking_payment",
]
ToolStatus = Literal["ok", "clarification", "auth_required", "unavailable"]
SearchText = Annotated[str, Field(min_length=1, max_length=120)]
OptionalSearchText = Annotated[
    SearchText | None, BeforeValidator(lambda value: (value.strip() or None) if isinstance(value, str) else value),
]
IsoDate = Annotated[str, Field(pattern=r"^\d{4}-\d{2}-\d{2}$")]
ClockTime = Annotated[str, Field(pattern=r"^\d{2}:\d{2}$")]
Vehicle = Literal["motorcycle", "car"]

PRIVATE_HISTORY_PREFIX = "Lịch đặt sân của bạn:"
PRIVATE_PAYMENT_PREFIX = "Thanh toán đơn của bạn:"


class ChatLocation(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, allow_inf_nan=False)

    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)
    radius_km: float | None = Field(default=None, gt=0)


class CommunityGamePreview(BaseModel):
    id: int
    court_name: str
    address: str
    date: str
    start: str
    end: str
    seats_left: int


class BookingPaymentPreview(BaseModel):
    model_config = ConfigDict(strict=True)

    booking_id: int = Field(gt=0, le=2**63 - 1)
    booking_date: IsoDate
    amount: int = Field(ge=0)
    status: Literal["UNPAID", "PENDING", "PAID", "FAILED"]
    momo_available: bool


class ToolResult(BaseModel):
    name: ToolName
    status: ToolStatus
    games: list[CommunityGamePreview] | None = Field(default=None, exclude_if=lambda value: value is None)
    payment: BookingPaymentPreview | None = Field(default=None, exclude_if=lambda value: value is None)


class ToolArgs(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)


class FindCourts(ToolArgs):
    tool: Literal["find_courts"]
    query: OptionalSearchText = None
    nearby: bool = False


class ClubLookup(ToolArgs):
    club_name: OptionalSearchText = None


class CourtPrices(ClubLookup):
    tool: Literal["court_prices"]


class CourtReviews(ClubLookup):
    tool: Literal["court_reviews"]


class CourtServices(ClubLookup):
    tool: Literal["court_services"]


class CourtDistance(ClubLookup):
    tool: Literal["court_distance"]
    origin_query: OptionalSearchText = None
    vehicle: Vehicle = "motorcycle"


class CourtWeather(ClubLookup):
    tool: Literal["court_weather"]
    area_query: OptionalSearchText = None
    date: IsoDate | None = None
    time_start: ClockTime | None = None
    duration_minutes: int | None = Field(default=None, ge=1, le=1440)
    include_travel: bool = False
    origin_query: OptionalSearchText = None
    vehicle: Vehicle = "motorcycle"


class CourtAvailability(ClubLookup):
    tool: Literal["court_availability"]
    date: IsoDate | None = None
    time_start: ClockTime | None = None
    window_start: ClockTime | None = None
    window_end: ClockTime | None = None
    duration_minutes: int | None = None
    field_name: OptionalSearchText = None


class MyBookings(ToolArgs):
    tool: Literal["my_bookings"]
    period: Literal["all", "upcoming", "past"] = "all"
    date: IsoDate | None = None


class BookingPayment(ToolArgs):
    tool: Literal["booking_payment"]
    booking_id: int | None = Field(default=None, gt=0, le=2**63 - 1)


class FindCommunityGames(ToolArgs):
    tool: Literal["find_community_games"]
    query: OptionalSearchText = None
    date: IsoDate | None = None


ToolCall = Annotated[
    FindCourts | CourtPrices | CourtReviews | CourtAvailability | MyBookings | CourtServices | FindCommunityGames
    | CourtWeather | CourtDistance | BookingPayment,
    Field(discriminator="tool"),
]
TOOL_CALL = TypeAdapter(ToolCall)
