package com.example.demo.service;

import com.example.demo.entity.BookingDetail;
import com.example.demo.repository.BookingDetailRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Quản lý trạng thái chọn slot trực tiếp (real-time presence) và tạm khóa 10 phút:
 * <ul>
 *   <li>{@code SELECTING}: người dùng đang chạm chọn slot trên lưới giờ (TTL 60s, gia hạn theo heartbeat).</li>
 *   <li>{@code LOCKED}: người dùng bấm "Tiếp theo" để sang bước xác nhận/thanh toán (TTL 10 phút).</li>
 * </ul>
 * Mọi thay đổi được phát tức thì qua {@link RealtimeEventHub} sự kiện {@code slot_presence}.
 */
@Service
public class SlotPresenceService {

    public static final String STATE_SELECTING = "SELECTING";
    public static final String STATE_LOCKED = "LOCKED";
    public static final Duration SELECTING_TTL = Duration.ofSeconds(60);
    public static final Duration LOCKED_TTL = Duration.ofMinutes(10);

    private static final DateTimeFormatter HH_MM = DateTimeFormatter.ofPattern("HH:mm");

    public record SlotKey(long clubId, String bookingDate, String fieldId, String timeStart) {}

    public record SlotRef(String fieldId, String timeStart) {}

    public record SlotHold(String clientId, String state, Instant expiresAt) {}

    public record HoldView(String fieldId, String timeStart, String clientId, String state, String expiresAt) {}

    public record SelectResult(List<HoldView> holds, List<SlotRef> conflicts) {}

    public record LockResult(boolean success, List<HoldView> holds, List<SlotRef> conflicts,
                             String expiresAt, String message) {}

    private record ClubDate(long clubId, String bookingDate) {}

    private final RealtimeEventHub eventHub;
    private final BookingDetailRepository bookingDetailRepository;
    private final Clock clock;

    private final ConcurrentHashMap<SlotKey, SlotHold> activeHolds = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, Object> clubLocks = new ConcurrentHashMap<>();

    @Autowired
    public SlotPresenceService(RealtimeEventHub eventHub,
                               BookingDetailRepository bookingDetailRepository) {
        this(eventHub, bookingDetailRepository, Clock.systemUTC());
    }

    SlotPresenceService(RealtimeEventHub eventHub,
                        BookingDetailRepository bookingDetailRepository,
                        Clock clock) {
        this.eventHub = eventHub;
        this.bookingDetailRepository = bookingDetailRepository;
        this.clock = clock;
    }

    public List<HoldView> snapshot(long clubId, String bookingDate) {
        String date = normalizeDate(bookingDate);
        if (date.isEmpty()) {
            return List.of();
        }
        synchronized (clubLock(clubId)) {
            purgeExpiredForClubDate(clubId, date, clock.instant());
            return buildSnapshot(clubId, date);
        }
    }

    public SelectResult updateSelection(long clubId,
                                        String bookingDate,
                                        String clientId,
                                        List<SlotRef> requestedSlots) {
        String date = normalizeDate(bookingDate);
        String cid = clientId == null ? "" : clientId.trim();
        if (date.isEmpty() || cid.isEmpty()) {
            return new SelectResult(List.of(), List.of());
        }

        List<SlotRef> slots = normalizeRequestedSlots(requestedSlots);
        List<SlotRef> conflicts = new ArrayList<>();
        List<HoldView> snapshot;

        synchronized (clubLock(clubId)) {
            Instant now = clock.instant();
            purgeExpiredForClubDate(clubId, date, now);

            // Xóa các slot SELECTING cũ của chính client trên ngày này để thay bằng danh sách mới.
            activeHolds.entrySet().removeIf(entry -> {
                SlotKey k = entry.getKey();
                SlotHold v = entry.getValue();
                return k.clubId() == clubId
                        && k.bookingDate().equals(date)
                        && STATE_SELECTING.equals(v.state())
                        && cid.equals(v.clientId());
            });

            List<BookingDetail> dbBookings = fetchDbBookings(clubId, date);
            Instant selectingExpiry = now.plus(SELECTING_TTL);

            for (SlotRef req : slots) {
                SlotKey key = new SlotKey(clubId, date, req.fieldId(), req.timeStart());
                SlotHold existing = activeHolds.get(key);
                if (existing != null && !cid.equals(existing.clientId())) {
                    conflicts.add(req);
                    continue;
                }
                if (isBookedInDb(dbBookings, req.fieldId(), req.timeStart())) {
                    conflicts.add(req);
                    continue;
                }
                // Nếu chính client đã LOCKED slot này (vd từ bước trước), giữ nguyên LOCKED.
                if (existing != null && STATE_LOCKED.equals(existing.state())) {
                    continue;
                }
                activeHolds.put(key, new SlotHold(cid, STATE_SELECTING, selectingExpiry));
            }

            snapshot = buildSnapshot(clubId, date);
        }

        publishPresence(clubId, date, snapshot);
        return new SelectResult(snapshot, conflicts);
    }

    public LockResult lockSlots(long clubId,
                                String bookingDate,
                                String clientId,
                                List<SlotRef> requestedSlots) {
        String date = normalizeDate(bookingDate);
        String cid = clientId == null ? "" : clientId.trim();
        List<SlotRef> slots = normalizeRequestedSlots(requestedSlots);
        if (date.isEmpty() || cid.isEmpty() || slots.isEmpty()) {
            return new LockResult(false, List.of(), List.of(), null,
                    "Vui lòng chọn ít nhất một khung giờ.");
        }

        List<SlotRef> conflicts = new ArrayList<>();
        List<HoldView> snapshot;
        Instant lockedUntil;

        synchronized (clubLock(clubId)) {
            Instant now = clock.instant();
            purgeExpiredForClubDate(clubId, date, now);
            List<BookingDetail> dbBookings = fetchDbBookings(clubId, date);

            for (SlotRef req : slots) {
                SlotKey key = new SlotKey(clubId, date, req.fieldId(), req.timeStart());
                SlotHold existing = activeHolds.get(key);
                if (existing != null && !cid.equals(existing.clientId())) {
                    conflicts.add(req);
                    continue;
                }
                if (isBookedInDb(dbBookings, req.fieldId(), req.timeStart())) {
                    conflicts.add(req);
                }
            }

            if (!conflicts.isEmpty()) {
                snapshot = buildSnapshot(clubId, date);
                return new LockResult(false, snapshot, conflicts, null,
                        "Một số khung giờ đã có người khác chọn, tạm khóa hoặc đặt trước.");
            }

            // Gỡ toàn bộ giữ chỗ cũ của client trên ngày này trước khi nâng cấp sang LOCKED 10 phút.
            activeHolds.entrySet().removeIf(entry -> {
                SlotKey k = entry.getKey();
                SlotHold v = entry.getValue();
                return k.clubId() == clubId
                        && k.bookingDate().equals(date)
                        && cid.equals(v.clientId());
            });

            lockedUntil = now.plus(LOCKED_TTL);
            for (SlotRef req : slots) {
                SlotKey key = new SlotKey(clubId, date, req.fieldId(), req.timeStart());
                activeHolds.put(key, new SlotHold(cid, STATE_LOCKED, lockedUntil));
            }
            snapshot = buildSnapshot(clubId, date);
        }

        publishPresence(clubId, date, snapshot);
        return new LockResult(true, snapshot, List.of(), lockedUntil.toString(),
                "Đã tạm khóa khung giờ trong 10 phút.");
    }

    public List<HoldView> releaseClientHolds(long clubId,
                                             String bookingDate,
                                             String clientId,
                                             boolean includeLocked) {
        String date = normalizeDate(bookingDate);
        String cid = clientId == null ? "" : clientId.trim();
        if (cid.isEmpty()) {
            return List.of();
        }

        Set<String> affectedDates = new LinkedHashSet<>();
        Map<String, List<HoldView>> snapshotsToPublish = new HashMap<>();

        synchronized (clubLock(clubId)) {
            Instant now = clock.instant();
            activeHolds.entrySet().removeIf(entry -> {
                SlotKey k = entry.getKey();
                SlotHold v = entry.getValue();
                if (!v.expiresAt().isAfter(now)) {
                    if (k.clubId() == clubId) {
                        affectedDates.add(k.bookingDate());
                    }
                    return true;
                }
                if (k.clubId() != clubId || !cid.equals(v.clientId())) {
                    return false;
                }
                if (!date.isEmpty() && !k.bookingDate().equals(date)) {
                    return false;
                }
                if (!includeLocked && STATE_LOCKED.equals(v.state())) {
                    return false;
                }
                affectedDates.add(k.bookingDate());
                return true;
            });

            for (String affectedDate : affectedDates) {
                snapshotsToPublish.put(affectedDate, buildSnapshot(clubId, affectedDate));
            }
        }

        for (Map.Entry<String, List<HoldView>> e : snapshotsToPublish.entrySet()) {
            publishPresence(clubId, e.getKey(), e.getValue());
        }
        return date.isEmpty() ? List.of() : snapshotsToPublish.getOrDefault(date, buildSnapshot(clubId, date));
    }

    /**
     * Khi một đơn đặt sân vừa commit vào DB, gỡ bỏ các giữ chỗ tạm thời trùng khung giờ đã đặt
     * để lưới chuyển thẳng sang trạng thái "Đã đặt".
     */
    public void releaseBookedSlots(long clubId, LocalDate bookingDate) {
        if (bookingDate == null) {
            return;
        }
        String date = bookingDate.toString();
        List<HoldView> snapshot = null;
        boolean changed = false;

        synchronized (clubLock(clubId)) {
            List<BookingDetail> dbBookings = fetchDbBookings(clubId, date);
            if (!dbBookings.isEmpty()) {
                changed = activeHolds.entrySet().removeIf(entry -> {
                    SlotKey k = entry.getKey();
                    return k.clubId() == clubId
                            && k.bookingDate().equals(date)
                            && isBookedInDb(dbBookings, k.fieldId(), k.timeStart());
                });
            }
            if (changed) {
                snapshot = buildSnapshot(clubId, date);
            }
        }

        if (changed) {
            publishPresence(clubId, date, snapshot);
        }
    }

    @Scheduled(fixedDelay = 10_000L)
    public void purgeExpiredHolds() {
        Instant now = clock.instant();
        Set<ClubDate> expiredPairs = new HashSet<>();
        for (Map.Entry<SlotKey, SlotHold> entry : activeHolds.entrySet()) {
            if (!entry.getValue().expiresAt().isAfter(now)) {
                expiredPairs.add(new ClubDate(entry.getKey().clubId(), entry.getKey().bookingDate()));
            }
        }
        if (expiredPairs.isEmpty()) {
            return;
        }
        for (ClubDate cd : expiredPairs) {
            List<HoldView> snapshot = null;
            boolean removed = false;
            synchronized (clubLock(cd.clubId())) {
                removed = purgeExpiredForClubDate(cd.clubId(), cd.bookingDate(), clock.instant());
                if (removed) {
                    snapshot = buildSnapshot(cd.clubId(), cd.bookingDate());
                }
            }
            if (removed) {
                publishPresence(cd.clubId(), cd.bookingDate(), snapshot);
            }
        }
    }

    private Object clubLock(long clubId) {
        return clubLocks.computeIfAbsent(clubId, ignored -> new Object());
    }

    private boolean purgeExpiredForClubDate(long clubId, String date, Instant now) {
        return activeHolds.entrySet().removeIf(entry ->
                entry.getKey().clubId() == clubId
                        && entry.getKey().bookingDate().equals(date)
                        && !entry.getValue().expiresAt().isAfter(now));
    }

    private List<HoldView> buildSnapshot(long clubId, String date) {
        List<HoldView> out = new ArrayList<>();
        for (Map.Entry<SlotKey, SlotHold> entry : activeHolds.entrySet()) {
            SlotKey k = entry.getKey();
            if (k.clubId() == clubId && k.bookingDate().equals(date)) {
                SlotHold v = entry.getValue();
                out.add(new HoldView(
                        k.fieldId(),
                        k.timeStart(),
                        v.clientId(),
                        v.state(),
                        v.expiresAt().toString()));
            }
        }
        out.sort(Comparator.comparing(HoldView::fieldId).thenComparing(HoldView::timeStart));
        return out;
    }

    private void publishPresence(long clubId, String date, List<HoldView> holds) {
        if (eventHub == null) {
            return;
        }
        eventHub.publish(
                RealtimeEventHub.clubChannel(clubId),
                "slot_presence",
                Map.of(
                        "clubId", clubId,
                        "bookingDate", date,
                        "holds", holds == null ? List.of() : holds));
    }

    private List<BookingDetail> fetchDbBookings(long clubId, String date) {
        if (bookingDetailRepository == null) {
            return List.of();
        }
        try {
            LocalDate localDate = LocalDate.parse(date);
            return bookingDetailRepository.findForCourtDay(clubId, localDate, LocalDateTime.now());
        } catch (Exception ignored) {
            return List.of();
        }
    }

    private static boolean isBookedInDb(List<BookingDetail> details, String fieldId, String timeStart) {
        if (details == null || details.isEmpty()) {
            return false;
        }
        LocalTime slotStart = parseTimeOrNull(timeStart);
        if (slotStart == null) {
            return false;
        }
        LocalTime slotEnd = slotStart.plusMinutes(30);
        for (BookingDetail detail : details) {
            if (detail.getFieldId() == null || detail.getTimeStart() == null || detail.getTimeEnd() == null) {
                continue;
            }
            if (!normalizeFieldId(detail.getFieldId()).equals(fieldId)) {
                continue;
            }
            if (detail.getTimeStart().isBefore(slotEnd) && slotStart.isBefore(detail.getTimeEnd())) {
                return true;
            }
        }
        return false;
    }

    private static List<SlotRef> normalizeRequestedSlots(List<SlotRef> raw) {
        if (raw == null || raw.isEmpty()) {
            return List.of();
        }
        LinkedHashSet<SlotRef> dedup = new LinkedHashSet<>();
        for (SlotRef item : raw) {
            if (item == null) {
                continue;
            }
            String field = normalizeFieldId(item.fieldId());
            String time = normalizeTime(item.timeStart());
            if (!field.isEmpty() && !time.isEmpty()) {
                dedup.add(new SlotRef(field, time));
            }
        }
        return List.copyOf(dedup);
    }

    private static String normalizeDate(String raw) {
        return raw == null ? "" : raw.trim();
    }

    private static String normalizeFieldId(String raw) {
        return raw == null ? "" : raw.trim().toUpperCase(Locale.ROOT);
    }

    private static String normalizeTime(String raw) {
        LocalTime parsed = parseTimeOrNull(raw);
        return parsed == null ? "" : parsed.format(HH_MM);
    }

    private static LocalTime parseTimeOrNull(String raw) {
        if (raw == null) {
            return null;
        }
        String trimmed = raw.trim();
        if (trimmed.isEmpty()) {
            return null;
        }
        try {
            String[] parts = trimmed.split(":");
            if (parts.length >= 2) {
                int hour = Integer.parseInt(parts[0]);
                int minute = Integer.parseInt(parts[1]);
                return LocalTime.of(hour, minute);
            }
        } catch (Exception ignored) {
            return null;
        }
        return null;
    }
}
