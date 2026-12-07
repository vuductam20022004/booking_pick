package com.example.demo.service;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.List;

@Service
public class CommunityGameService {
    private static final ZoneId COURT_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");
    private static final int PAGE_SIZE = 20;
    private static final String GAME_VIEW = """
            SELECT g.id, g.capacity, g.note,
                   CASE WHEN g.closed = 1 OR d.trang_thai_check_in = -1 THEN 1 ELSE 0 END AS closed,
                   s.id AS club_id, s.nameSan, s.diaChi,
                   b.user_id, u.fullName, b.booking_date, d.field_id, d.time_start, d.time_end,
                   (SELECT COUNT(*) FROM dbo.community_guest c WHERE c.game_id = g.id) AS guest_count,
                   CASE WHEN EXISTS (SELECT 1 FROM dbo.community_guest c
                        WHERE c.game_id = g.id AND c.user_id = ?) THEN 1 ELSE 0 END AS joined
            FROM dbo.community_game g
            JOIN dbo.booking_detail d ON d.id = g.booking_detail_id
            JOIN dbo.booking b ON b.id = d.booking_id
            JOIN dbo.san s ON s.id = b.club_id
            JOIN dbo.users u ON u.id = b.user_id
            """;

    private final JdbcTemplate jdbc;

    public CommunityGameService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public List<Game> list(long user, boolean mine, boolean available, int page) {
        if (page < 0 || page > 1000) throw new BusinessException(ErrorCode.BAD_REQUEST);
        var now = LocalDateTime.now(COURT_ZONE);
        String membership = """
                (b.user_id = ? OR EXISTS (SELECT 1 FROM dbo.community_guest c
                    WHERE c.game_id = g.id AND c.user_id = ?))
                """;
        String scope = mine ? membership
                : "((g.closed = 0 AND COALESCE(d.trang_thai_check_in, 0) <> -1) OR " + membership + ")";
        String availability = available ? """
                 AND g.closed=0 AND COALESCE(d.trang_thai_check_in, 0) <> -1
                 AND (SELECT COUNT(*) FROM dbo.community_guest c WHERE c.game_id=g.id) < g.capacity
                """ : "";
        return jdbc.query(GAME_VIEW + """
                WHERE (b.booking_date > ? OR (b.booking_date = ? AND d.time_start > CAST(? AS time)))
                  AND
                """ + scope + availability + """
                ORDER BY b.booking_date, d.time_start, g.id
                OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
                """, gameMapper(user), user, now.toLocalDate(), now.toLocalDate(),
                now.toLocalTime(), user, user, page * PAGE_SIZE, PAGE_SIZE);
    }

    public Game forSlot(long user, long slot) {
        return jdbc.query(GAME_VIEW + " WHERE g.booking_detail_id = ? AND b.user_id = ?",
                gameMapper(user), user, slot, user).stream().findFirst().orElse(null);
    }

    public Game detail(long user, long gameId) {
        Game game = get(user, gameId);
        if (!game.open() && !game.host() && !game.joined()) throw notFound();
        return game;
    }

    @Transactional
    public Game create(long user, long slot, int capacity, String note) {
        var start = jdbc.query("""
                SELECT b.booking_date, d.time_start
                FROM dbo.booking_detail d WITH (UPDLOCK, HOLDLOCK)
                JOIN dbo.booking b ON b.id = d.booking_id
                WHERE d.id = ? AND b.user_id = ? AND COALESCE(d.trang_thai_check_in, 0) <> -1
                """, (rs, row) -> rs.getDate(1).toLocalDate().atTime(rs.getTime(2).toLocalTime()),
                slot, user).stream().findFirst().orElseThrow(CommunityGameService::notFound);
        Game existing = forSlot(user, slot);
        if (existing != null) return existing;
        if (!start.isAfter(LocalDateTime.now(COURT_ZONE))) {
            throw new BusinessException(ErrorCode.CONFLICT, "Khung giờ này đã bắt đầu");
        }
        jdbc.update("INSERT INTO dbo.community_game (booking_detail_id, capacity, note) VALUES (?, ?, ?)",
                slot, capacity, note == null ? "" : note.strip());
        return forSlot(user, slot);
    }

    @Transactional
    public Game join(long user, long gameId) {
        Game game = lockGame(user, gameId);
        if (game.host()) throw new BusinessException(ErrorCode.FORBIDDEN, "Bạn là chủ kèo này");
        if (game.joined()) return game;
        if (!game.open()) throw new BusinessException(ErrorCode.CONFLICT, "Kèo đã ngừng nhận người");
        if (game.guestCount() >= game.capacity()) {
            throw new BusinessException(ErrorCode.CONFLICT, "Kèo đã hết chỗ");
        }
        jdbc.update("INSERT INTO dbo.community_guest (game_id, user_id) VALUES (?, ?)", gameId, user);
        return get(user, gameId);
    }

    @Transactional
    public Game leave(long user, long gameId) {
        lockGame(user, gameId);
        jdbc.update("DELETE FROM dbo.community_guest WHERE game_id = ? AND user_id = ?", gameId, user);
        return get(user, gameId);
    }

    @Transactional
    public Game close(long user, long gameId) {
        if (!lockGame(user, gameId).host()) throw new BusinessException(ErrorCode.FORBIDDEN);
        jdbc.update("UPDATE dbo.community_game SET closed = 1 WHERE id = ?", gameId);
        return get(user, gameId);
    }

    private Game lockGame(long user, long gameId) {
        if (jdbc.queryForList("SELECT id FROM dbo.community_game WITH (UPDLOCK, HOLDLOCK) WHERE id = ?",
                Long.class, gameId).isEmpty()) throw notFound();
        return get(user, gameId);
    }

    private Game get(long user, long gameId) {
        return jdbc.query(GAME_VIEW + " WHERE g.id = ?", gameMapper(user), user, gameId)
                .stream().findFirst().orElseThrow(CommunityGameService::notFound);
    }

    private static RowMapper<Game> gameMapper(long user) {
        return (rs, row) -> {
            LocalDate date = rs.getDate("booking_date").toLocalDate();
            LocalTime start = rs.getTime("time_start").toLocalTime();
            boolean closed = rs.getBoolean("closed");
            return new Game(rs.getLong("id"), rs.getLong("club_id"), rs.getString("nameSan"),
                    rs.getString("diaChi"), rs.getString("fullName"), date, start,
                    rs.getTime("time_end").toLocalTime(), rs.getString("field_id"),
                    rs.getInt("capacity"), rs.getInt("guest_count"), rs.getString("note"),
                    !closed && date.atTime(start).isAfter(LocalDateTime.now(COURT_ZONE)),
                    closed, rs.getLong("user_id") == user, rs.getBoolean("joined"));
        };
    }

    private static BusinessException notFound() {
        return new BusinessException(ErrorCode.NOT_FOUND);
    }

    public record Game(long id, long clubId, String courtName, String address, String organizer,
                       LocalDate date, LocalTime start, LocalTime end, String field,
                       int capacity, int guestCount, String note, boolean open, boolean closed,
                       boolean host, boolean joined) {}
}
