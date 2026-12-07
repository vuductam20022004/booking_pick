package com.example.demo.service;

import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.TimeZone;
import java.util.UUID;

@Service
public class CommunityGroupService {
    private static final int GROUP_PAGE_SIZE = 20;
    private static final int MESSAGE_PAGE_SIZE = 50;
    private static final String GROUP_VIEW = """
            SELECT g.id, g.name, g.description, g.region, g.visibility, g.owner_id,
                COALESCE(m.state, 'LEFT') AS state, COALESCE(m.invited, 0) AS invited,
                (SELECT COUNT(*) FROM dbo.community_group_member members
                   WHERE members.group_id=g.id AND members.state='ACTIVE') AS member_count
            FROM dbo.community_group g
            LEFT JOIN dbo.community_group_member m ON m.group_id=g.id AND m.user_id=?
            """;
    private static final String MESSAGE_VIEW = """
            SELECT msg.id, msg.revision, msg.sender_id, u.fullName, msg.body, msg.sent_at, msg.hidden
            FROM dbo.community_group_message msg JOIN dbo.users u ON u.id=msg.sender_id
            WHERE msg.group_id=?
            """;
    private static final Membership NEW_MEMBER = new Membership(MemberState.LEFT, false);

    private final JdbcTemplate jdbc;
    private final SocialService social;
    private final RealtimeEventHub eventHub;

    public CommunityGroupService(JdbcTemplate jdbc, SocialService social) {
        this(jdbc, social, null);
    }

    @Autowired
    public CommunityGroupService(JdbcTemplate jdbc, SocialService social, RealtimeEventHub eventHub) {
        this.jdbc = jdbc;
        this.social = social;
        this.eventHub = eventHub;
    }

    public boolean isActiveMember(long actor, long groupId) {
        return member(groupId, actor).active();
    }

    public List<Group> list(long actor, Scope scope, String term, int page) {
        String q = optional(term);
        if (q.length() > 80) throw new BusinessException(ErrorCode.BAD_REQUEST);
        String filter = switch (scope) {
            case DISCOVER -> "g.visibility='PUBLIC'";
            case MINE -> "m.state='ACTIVE'";
            case INVITES -> "m.invited=1";
        };
        return jdbc.query(GROUP_VIEW + " WHERE " + filter + """
                  AND (?='' OR CHARINDEX(?, g.name COLLATE Latin1_General_100_CI_AI)>0
                    OR CHARINDEX(?, g.region COLLATE Latin1_General_100_CI_AI)>0)
                ORDER BY g.id DESC OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
                """, groupMapper(actor), actor, q, q, q, pageOffset(page), GROUP_PAGE_SIZE);
    }

    public Group detail(long actor, long groupId) {
        return jdbc.query(GROUP_VIEW + """
                WHERE g.id=? AND (g.visibility='PUBLIC' OR m.state='ACTIVE' OR m.invited=1)
                """, groupMapper(actor), actor, groupId).stream().findFirst()
                .orElseThrow(CommunityGroupService::notFound);
    }

    @Transactional
    public Group create(long actor, UUID clientId, String rawName, String rawDescription,
                        String rawRegion, Visibility visibility) {
        String name = rawName.strip();
        if (name.isEmpty()) throw new BusinessException(ErrorCode.BAD_REQUEST);
        String description = optional(rawDescription);
        String region = optional(rawRegion);
        Long existing = jdbc.query("""
                SELECT id FROM dbo.community_group WITH (UPDLOCK, HOLDLOCK)
                WHERE created_by=? AND client_id=?
                """, (rs, row) -> rs.getLong(1), actor, clientId.toString()).stream().findFirst().orElse(null);
        if (existing != null) {
            Group group = detail(actor, existing);
            if (!group.name().equals(name) || !group.description().equals(description)
                    || !group.region().equals(region) || group.visibility() != visibility) {
                throw new BusinessException(ErrorCode.CONFLICT, "Mã yêu cầu đã dùng cho nhóm khác");
            }
            return group;
        }
        long id = jdbc.queryForObject("""
                INSERT dbo.community_group (owner_id, created_by, client_id, name, description, region, visibility)
                OUTPUT INSERTED.id VALUES (?, ?, ?, ?, ?, ?, ?)
                """, Long.class, actor, actor, clientId.toString(), name, description, region, visibility.name());
        setMember(id, actor, MemberState.ACTIVE, false);
        return detail(actor, id);
    }

    @Transactional
    public Group join(long actor, long groupId) {
        Room room = lockRoom(groupId);
        Membership member = visibleMember(room, actor);
        if (member.active()) return detail(actor, groupId);
        if (room.visibility() != Visibility.PUBLIC || member.state() == MemberState.REMOVED) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Bạn cần lời mời để vào nhóm");
        }
        setMember(groupId, actor, MemberState.ACTIVE, false);
        return detail(actor, groupId);
    }

    @Transactional
    public void leave(long actor, long groupId) {
        Room room = lockRoom(groupId);
        if (room.owner() == actor) {
            throw new BusinessException(ErrorCode.CONFLICT, "Hãy chuyển quyền chủ nhóm trước khi rời");
        }
        Membership member = visibleMember(room, actor);
        if (member.active()) setMember(groupId, actor, MemberState.LEFT, false);
    }

    @Transactional(readOnly = true)
    public List<Member> members(long actor, long groupId, int page) {
        Room room = readableRoom(groupId);
        requireMember(room, actor);
        return jdbc.query("""
                SELECT u.id, u.fullName, m.invited FROM dbo.community_group_member m
                JOIN dbo.users u ON u.id=m.user_id
                WHERE m.group_id=? AND (m.state='ACTIVE' OR (?=1 AND m.invited=1))
                ORDER BY CASE WHEN u.id=? THEN 0 ELSE 1 END, m.invited, u.fullName, u.id
                OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
                """, (rs, row) -> new Member(rs.getLong("id"), rs.getString("fullName"),
                        rs.getLong("id") == room.owner(), rs.getBoolean("invited")),
                groupId, room.owner() == actor ? 1 : 0, room.owner(), pageOffset(page), GROUP_PAGE_SIZE);
    }

    @Transactional
    public void invite(long actor, long groupId, long target) {
        requireOwner(lockRoom(groupId), actor);
        if (actor == target || !social.areFriends(actor, target)) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Bạn có thể mời từ danh sách bạn bè");
        }
        Membership member = member(groupId, target);
        if (!member.active()) setMember(groupId, target, member.state(), true);
    }

    @Transactional
    public void revokeInvitation(long actor, long groupId, long target) {
        requireOwner(lockRoom(groupId), actor);
        jdbc.update("UPDATE dbo.community_group_member SET invited=0 WHERE group_id=? AND user_id=?",
                groupId, target);
    }

    @Transactional
    public Group accept(long actor, long groupId) {
        Room room = lockRoom(groupId);
        Membership member = visibleMember(room, actor);
        if (member.active()) return detail(actor, groupId);
        if (!member.invited()) throw notFound();
        setMember(groupId, actor, MemberState.ACTIVE, false);
        return detail(actor, groupId);
    }

    @Transactional
    public void decline(long actor, long groupId) {
        visibleMember(lockRoom(groupId), actor);
        jdbc.update("UPDATE dbo.community_group_member SET invited=0 WHERE group_id=? AND user_id=?",
                groupId, actor);
    }

    @Transactional
    public void remove(long actor, long groupId, long target) {
        requireOwner(lockRoom(groupId), actor);
        if (actor == target) throw new BusinessException(ErrorCode.CONFLICT);
        jdbc.update("""
                UPDATE dbo.community_group_member SET state='REMOVED', invited=0
                WHERE group_id=? AND user_id=? AND state='ACTIVE'
                """, groupId, target);
    }

    @Transactional
    public Group transfer(long actor, long groupId, long target) {
        Room room = lockRoom(groupId);
        requireOwner(room, actor);
        if (!member(groupId, target).active()) {
            throw new BusinessException(ErrorCode.CONFLICT, "Người nhận cần là thành viên của nhóm");
        }
        jdbc.update("UPDATE dbo.community_group SET owner_id=? WHERE id=?", target, groupId);
        return detail(actor, groupId);
    }

    @Transactional(readOnly = true)
    public MessagePage messages(long actor, long groupId, Long before, Long after) {
        Room room = readableRoom(groupId);
        requireMember(room, actor);
        if ((before != null && before <= 0)
                || (after != null && (before != null || after < 0 || after > room.version()))) {
            throw new BusinessException(ErrorCode.BAD_REQUEST);
        }

        List<StoredMessage> rows;
        if (after != null) {
            rows = jdbc.query(MESSAGE_VIEW + """
                    AND msg.revision>? ORDER BY msg.revision OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY
                    """, messageMapper(), groupId, after, MESSAGE_PAGE_SIZE + 1);
        } else {
            String boundary = before == null ? "" : " AND msg.id<?";
            var args = new ArrayList<>();
            args.add(groupId);
            if (before != null) args.add(before);
            args.add(MESSAGE_PAGE_SIZE + 1);
            rows = jdbc.query(MESSAGE_VIEW + boundary + """
                     ORDER BY msg.id DESC OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY
                    """, messageMapper(), args.toArray());
        }
        boolean hasMore = rows.size() > MESSAGE_PAGE_SIZE;
        if (hasMore) rows = rows.subList(0, MESSAGE_PAGE_SIZE);
        if (after == null) Collections.reverse(rows);
        long cursor = after != null && hasMore ? rows.getLast().revision() : room.version();
        return new MessagePage(rows.stream().map(row -> row.forUser(actor)).toList(), cursor, hasMore);
    }

    @Transactional
    public Message send(long actor, long groupId, UUID clientId, String rawBody) {
        String body = rawBody.strip();
        if (body.isEmpty()) throw new BusinessException(ErrorCode.BAD_REQUEST);
        Room room = lockRoom(groupId);
        requireMember(room, actor);
        StoredMessage existing = byClientId(groupId, actor, clientId);
        if (existing != null) {
            if (!existing.body().equals(body)) throw new BusinessException(ErrorCode.CONFLICT);
            return existing.forUser(actor);
        }
        long revision = bumpVersion(groupId);
        jdbc.update("""
                INSERT dbo.community_group_message (group_id, sender_id, client_id, revision, body)
                VALUES (?, ?, ?, ?, ?)
                """, groupId, actor, clientId.toString(), revision, body);
        Message created = byClientId(groupId, actor, clientId).forUser(actor);
        if (eventHub != null) {
            eventHub.publishAfterCommit(
                    RealtimeEventHub.groupChannel(groupId),
                    "group_message",
                    Map.of("type", "GROUP_MESSAGE", "groupId", groupId, "revision", revision));
        }
        return created;
    }

    @Transactional
    public void hide(long actor, long groupId, long messageId) {
        requireOwner(lockRoom(groupId), actor);
        StoredMessage message = jdbc.query(MESSAGE_VIEW + " AND msg.id=?", messageMapper(), groupId, messageId)
                .stream().findFirst().orElseThrow(CommunityGroupService::notFound);
        if (!message.hidden()) {
            long revision = bumpVersion(groupId);
            jdbc.update("UPDATE dbo.community_group_message SET hidden=1, revision=? WHERE group_id=? AND id=?",
                    revision, groupId, messageId);
            if (eventHub != null) {
                eventHub.publishAfterCommit(
                        RealtimeEventHub.groupChannel(groupId),
                        "group_message",
                        Map.of("type", "GROUP_MESSAGE_HIDDEN", "groupId", groupId, "revision", revision));
            }
        }
    }

    private StoredMessage byClientId(long groupId, long actor, UUID clientId) {
        return jdbc.query(MESSAGE_VIEW + " AND msg.sender_id=? AND msg.client_id=?",
                messageMapper(), groupId, actor, clientId.toString()).stream().findFirst().orElse(null);
    }

    private long bumpVersion(long groupId) {
        return jdbc.queryForObject("""
                UPDATE dbo.community_group SET message_version=message_version+1
                OUTPUT INSERTED.message_version WHERE id=?
                """, Long.class, groupId);
    }

    private Room lockRoom(long groupId) {
        return room(groupId, "WITH (XLOCK, HOLDLOCK)");
    }

    private Room readableRoom(long groupId) {
        return room(groupId, "WITH (HOLDLOCK)");
    }

    private Room room(long groupId, String hint) {
        return jdbc.query("SELECT owner_id, visibility, message_version FROM dbo.community_group "
                        + hint + " WHERE id=?", (rs, row) -> new Room(groupId, rs.getLong(1),
                        Visibility.valueOf(rs.getString(2)), rs.getLong(3)), groupId)
                .stream().findFirst().orElseThrow(CommunityGroupService::notFound);
    }

    private Membership member(long groupId, long actor) {
        return jdbc.query("SELECT state, invited FROM dbo.community_group_member WHERE group_id=? AND user_id=?",
                (rs, row) -> new Membership(MemberState.valueOf(rs.getString(1)), rs.getBoolean(2)),
                groupId, actor).stream().findFirst().orElse(NEW_MEMBER);
    }

    private void setMember(long group, long user, MemberState state, boolean invited) {
        int updated = jdbc.update("""
                UPDATE dbo.community_group_member SET state=?, invited=? WHERE group_id=? AND user_id=?
                """, state.name(), invited, group, user);
        if (updated == 0) {
            jdbc.update("INSERT dbo.community_group_member (group_id, user_id, state, invited) VALUES (?, ?, ?, ?)",
                    group, user, state.name(), invited);
        }
    }

    private Membership visibleMember(Room room, long actor) {
        Membership membership = member(room.id(), actor);
        if (room.visibility() == Visibility.PRIVATE && !membership.active() && !membership.invited()) {
            throw notFound();
        }
        return membership;
    }

    private void requireMember(Room room, long actor) {
        if (!visibleMember(room, actor).active()) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Hãy tham gia nhóm để đọc và gửi tin");
        }
    }

    private void requireOwner(Room room, long actor) {
        visibleMember(room, actor);
        if (room.owner() != actor) throw new BusinessException(ErrorCode.FORBIDDEN);
    }

    private static RowMapper<Group> groupMapper(long actor) {
        return (rs, row) -> {
            Visibility visibility = Visibility.valueOf(rs.getString("visibility"));
            MemberState state = MemberState.valueOf(rs.getString("state"));
            boolean invited = rs.getBoolean("invited");
            return new Group(rs.getLong("id"), rs.getString("name"), rs.getString("description"),
                    rs.getString("region"), visibility, rs.getInt("member_count"),
                    rs.getLong("owner_id") == actor, state == MemberState.ACTIVE, invited,
                    visibility == Visibility.PUBLIC && state == MemberState.LEFT && !invited);
        };
    }

    private static RowMapper<StoredMessage> messageMapper() {
        return (rs, row) -> new StoredMessage(rs.getLong("id"), rs.getLong("revision"),
                rs.getLong("sender_id"), rs.getString("fullName"), rs.getString("body"),
                rs.getTimestamp("sent_at", Calendar.getInstance(TimeZone.getTimeZone("UTC"))).toInstant(),
                rs.getBoolean("hidden"));
    }

    private static int pageOffset(int page) {
        if (page < 0 || page > 1000) throw new BusinessException(ErrorCode.BAD_REQUEST);
        return page * GROUP_PAGE_SIZE;
    }

    private static String optional(String value) {
        return value == null ? "" : value.strip();
    }

    private static BusinessException notFound() {
        return new BusinessException(ErrorCode.NOT_FOUND);
    }

    public enum Scope { DISCOVER, MINE, INVITES }
    public enum Visibility { PUBLIC, PRIVATE }
    private enum MemberState { ACTIVE, LEFT, REMOVED }

    private record Room(long id, long owner, Visibility visibility, long version) {}
    private record Membership(MemberState state, boolean invited) {
        boolean active() { return state == MemberState.ACTIVE; }
    }

    private record StoredMessage(long id, long revision, long senderId, String senderName, String body,
                                 Instant sentAt, boolean hidden) {
        Message forUser(long actor) {
            return new Message(id, revision, senderName, senderId == actor, hidden ? null : body, sentAt, hidden);
        }
    }

    public record Group(long id, String name, String description, String region, Visibility visibility,
                        int memberCount, boolean owner, boolean joined, boolean invited, boolean canJoin) {}
    public record Member(long id, String name, boolean owner, boolean invited) {}
    public record Message(long id, long revision, String senderName, boolean mine, String body,
                          Instant sentAt, boolean hidden) {}
    public record MessagePage(List<Message> messages, long cursor, boolean hasMore) {}
}
