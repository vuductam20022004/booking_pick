"""Read upcoming community games through the authenticated Java API."""
from datetime import date, time

from ..booking.planner import PlanError
from ..clients.booking_api import BookingApiClient
from .catalog import MAX_ROWS, _matches, _search_key, rows, short_text
from .schema import CommunityGamePreview, FindCommunityGames

PAGE_SIZE = 20
MAX_PAGES = 3


def find_community_games(api: BookingApiClient, call: FindCommunityGames, token: str,
                         today: date) -> tuple[str, list[CommunityGamePreview]]:
    try:
        day = date.fromisoformat(call.date) if call.date else None
    except ValueError as exc:
        raise PlanError("Ngày tìm kèo chưa hợp lệ.") from exc
    if day and day < today:
        raise PlanError("Ngày tìm kèo đã qua rồi.")
    query = _search_key(call.query or "")
    games = []
    seen: set[int] = set()
    exhausted = False
    for page in range(MAX_PAGES):
        batch = rows(api.available_games(token, page))
        for row in batch:
            try:
                game_day = date.fromisoformat(row["date"])
                start = time.fromisoformat(row["start"])
                end = time.fromisoformat(row["end"])
            except (TypeError, ValueError, KeyError):
                continue
            if day and game_day > day:
                exhausted = True
                break
            name = short_text(row.get("courtName"))
            address = short_text(row.get("address"))
            capacity, guests, game_id = row.get("capacity"), row.get("guestCount"), row.get("id")
            if (game_day < today or day and game_day != day or start.tzinfo or end.tzinfo or start >= end
                    or not name or row.get("open") is not True or row.get("closed") is True
                    or any(type(value) is not int for value in (capacity, guests, game_id))
                    or not 0 <= guests < capacity or game_id <= 0 or game_id in seen
                    or query and not (_matches(query, name) or _matches(query, address))):
                continue
            games.append(CommunityGamePreview(id=game_id, court_name=name, address=address,
                                              date=game_day.isoformat(), start=start.strftime("%H:%M"),
                                              end=end.strftime("%H:%M"), seats_left=capacity - guests))
            seen.add(game_id)
            if len(games) == MAX_ROWS:
                break
        if exhausted or len(batch) < PAGE_SIZE or len(games) == MAX_ROWS:
            exhausted = exhausted or len(batch) < PAGE_SIZE
            break
    if not games:
        if exhausted:
            return "Mình chưa thấy kèo Xé vé còn chỗ khớp yêu cầu.", games
        return "Mình chưa thấy kèo phù hợp trong các trang đã tra. Bạn xem thêm ở tab Cộng đồng nhé.", games
    lines = [f"- {game.court_name} · {game.date} {game.start}–{game.end} · còn {game.seats_left} chỗ"
             for game in games]
    return f"Kèo Xé vé còn chỗ ({len(games)} kết quả):\n" + "\n".join(lines), games
