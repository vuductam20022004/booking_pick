package com.example.demo.service;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Calendar;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.TimeZone;
import java.util.UUID;

@Service
public class SocialService {
    private static final int CONTACT_PAGE_SIZE = 20;
    private static final int MESSAGE_PAGE_SIZE = 50;
    private static final String CONTACT_VIEW = """
            SELECT u.id, u.fullName, CASE
                WHEN f.id IS NULL THEN 'NONE'
                WHEN f.accepted = 1 THEN 'FRIEND'
                WHEN f.requester_id = u.id THEN 'INCOMING'
                ELSE 'OUTGOING'
            END AS state
            """;
    private static final String MESSAGE_VIEW = """
            SELECT id, sender_id, body, sent_at
            FROM dbo.direct_message
            WHERE friendship_id = ?
            """;
    private static final RowMapper<Contact> CONTACT = (rs, row) ->
            new Contact(rs.getLong("id"), rs.getString("fullName"), State.valueOf(rs.getString("state")));

    private final JdbcTemplate jdbc;
    private final RealtimeEventHub eventHub;

    public SocialService(JdbcTemplate jdbc) {
        this(jdbc, null);
    }

    @Autowired
    public SocialService(JdbcTemplate jdbc, RealtimeEventHub eventHub) {
        this.jdbc = jdbc;
        this.eventHub = eventHub;
    }

    public List<Contact> search(long user, String query, int page) {
        String name = query.strip();
        if (name.length() < 2 || name.length() > 100) throw new BusinessException(ErrorCode.BAD_REQUEST);
        return jdbc.query(CONTACT_VIEW + """
                FROM dbo.users u
                LEFT JOIN dbo.friendship f ON (f.user_low = ? AND f.user_high = u.id)
                    OR (f.user_high = ? AND f.user_low = u.id)
                WHERE u.id <> ? AND CHARINDEX(LOWER(?), LOWER(u.fullName)) > 0
                ORDER BY u.fullName, u.id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
                """, CONTACT, user, user, user, name, offset(page), CONTACT_PAGE_SIZE);
    }

    public List<Contact> contacts(long user, State state, int page) {
        if (state == State.NONE) throw new BusinessException(ErrorCode.BAD_REQUEST);
        return jdbc.query("""
                WITH connections AS (
                """ + CONTACT_VIEW + """
                    FROM dbo.friendship f
                    JOIN dbo.users u ON u.id = CASE WHEN f.user_low = ? THEN f.user_high ELSE f.user_low END
                    WHERE f.user_low = ? OR f.user_high = ?
                )
                SELECT id, fullName, state FROM connections
                WHERE state = ?
                ORDER BY fullName, id OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
                """, CONTACT, user, user, user, state.name(), offset(page), CONTACT_PAGE_SIZE);
    }

    @Transactional
    public Contact request(long user, long peer) {
        Pair pair = pair(user, peer);
        Friendship previous = find(pair, true);
        if (previous == null) {
            Contact contact = contact(peer, State.OUTGOING);
            jdbc.update("INSERT INTO dbo.friendship (user_low, user_high, requester_id) VALUES (?, ?, ?)",
                    pair.low(), pair.high(), user);
            return contact;
        }
        return contact(peer, previous.state(user));
    }

    @Transactional
    public Contact accept(long user, long peer) {
        Friendship friendship = requireFriendship(pair(user, peer), true);
        if (friendship.requester() == user) throw new BusinessException(ErrorCode.FORBIDDEN);
        if (!friendship.accepted()) {
            jdbc.update("UPDATE dbo.friendship SET accepted = 1 WHERE id = ?", friendship.id());
        }
        return contact(peer, State.FRIEND);
    }

    @Transactional
    public void dismiss(long user, long peer) {
        Friendship friendship = find(pair(user, peer), true);
        if (friendship == null) return;
        if (friendship.accepted()) {
            throw new BusinessException(ErrorCode.CONFLICT, "Lời mời đã được chấp nhận");
        }
        jdbc.update("DELETE FROM dbo.friendship WHERE id = ?", friendship.id());
    }

    public List<Message> messages(long user, long peer, Long after, Long before) {
        if ((after != null && before != null) || (after != null && after <= 0) || (before != null && before <= 0)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST);
        }
        long friendship = requireAccepted(pair(user, peer), false).id();
        if (after != null) {
            return jdbc.query(MESSAGE_VIEW + " AND id > ? ORDER BY id OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY",
                    messageMapper(user), friendship, after, MESSAGE_PAGE_SIZE);
        }
        List<Message> messages = before == null
                ? jdbc.query(MESSAGE_VIEW + " ORDER BY id DESC OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY",
                        messageMapper(user), friendship, MESSAGE_PAGE_SIZE)
                : jdbc.query(MESSAGE_VIEW + " AND id < ? ORDER BY id DESC OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY",
                        messageMapper(user), friendship, before, MESSAGE_PAGE_SIZE);
        Collections.reverse(messages);
        return messages;
    }

    @Transactional
    public Message send(long user, long peer, UUID clientId, String body) {
        String text = body.strip();
        if (text.isEmpty()) throw new BusinessException(ErrorCode.BAD_REQUEST);
        long friendship = requireAccepted(pair(user, peer), true).id();
        Message previous = sent(friendship, user, clientId);
        if (previous != null) {
            if (!previous.body().equals(text)) {
                throw new BusinessException(ErrorCode.CONFLICT, "Mã gửi đã được dùng cho một tin nhắn khác");
            }
            return previous;
        }
        jdbc.update("INSERT INTO dbo.direct_message (friendship_id, sender_id, client_id, body) VALUES (?, ?, ?, ?)",
                friendship, user, clientId.toString(), text);
        Message created = sent(friendship, user, clientId);
        if (eventHub != null && created != null) {
            Map<String, Object> payload = Map.of(
                    "type", "DIRECT_MESSAGE",
                    "senderId", user,
                    "peerId", peer,
                    "messageId", created.id());
            eventHub.publishAfterCommit(RealtimeEventHub.userChannel(peer), "direct_message", payload);
            eventHub.publishAfterCommit(RealtimeEventHub.userChannel(user), "direct_message", payload);
        }
        return created;
    }

    private Message sent(long friendship, long user, UUID clientId) {
        return jdbc.query(MESSAGE_VIEW + " AND sender_id = ? AND client_id = ?",
                messageMapper(user), friendship, user, clientId.toString()).stream().findFirst().orElse(null);
    }

    private Contact contact(long peer, State state) {
        return jdbc.query("SELECT id, fullName FROM dbo.users WHERE id = ?",
                (rs, row) -> new Contact(rs.getLong(1), rs.getString(2), state), peer)
                .stream().findFirst().orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND));
    }

    private Friendship find(Pair pair, boolean lock) {
        String hint = lock ? " WITH (UPDLOCK, HOLDLOCK)" : "";
        return jdbc.query("SELECT id, requester_id, accepted FROM dbo.friendship" + hint
                        + " WHERE user_low = ? AND user_high = ?",
                (rs, row) -> new Friendship(rs.getLong(1), rs.getLong(2), rs.getBoolean(3)),
                pair.low(), pair.high()).stream().findFirst().orElse(null);
    }

    public boolean areFriends(long user, long peer) {
        Friendship friendship = find(pair(user, peer), false);
        return friendship != null && friendship.accepted();
    }

    private Friendship requireFriendship(Pair pair, boolean lock) {
        Friendship friendship = find(pair, lock);
        if (friendship == null) throw new BusinessException(ErrorCode.NOT_FOUND);
        return friendship;
    }

    private Friendship requireAccepted(Pair pair, boolean lock) {
        Friendship friendship = find(pair, lock);
        if (friendship == null || !friendship.accepted()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Chỉ bạn bè mới có thể nhắn tin riêng");
        }
        return friendship;
    }

    private static RowMapper<Message> messageMapper(long user) {
        return (rs, row) -> new Message(rs.getLong("id"), rs.getLong("sender_id") == user, rs.getString("body"),
                rs.getTimestamp("sent_at", Calendar.getInstance(TimeZone.getTimeZone("UTC"))).toInstant());
    }

    private static Pair pair(long user, long peer) {
        if (peer <= 0 || user == peer) throw new BusinessException(ErrorCode.BAD_REQUEST);
        return new Pair(Math.min(user, peer), Math.max(user, peer));
    }

    private static int offset(int page) {
        if (page < 0 || page > 1000) throw new BusinessException(ErrorCode.BAD_REQUEST);
        return page * CONTACT_PAGE_SIZE;
    }

    private record Pair(long low, long high) {}
    private record Friendship(long id, long requester, boolean accepted) {
        State state(long user) {
            if (accepted) return State.FRIEND;
            return requester == user ? State.OUTGOING : State.INCOMING;
        }
    }

    public enum State { NONE, FRIEND, INCOMING, OUTGOING }
    public record Contact(long id, String fullName, State state) {}
    public record Message(long id, boolean mine, String body, Instant sentAt) {}
}
