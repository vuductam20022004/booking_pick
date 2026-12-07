package com.example.demo.service;

import com.example.demo.entity.Booking;
import com.example.demo.entity.ChuSan;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.repository.ChuSanRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.sql.Date;
import java.sql.Time;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * Nghiệp vụ quản trị dành riêng cho Chủ sân (Owner Portal).
 * Mọi thao tác đều giới hạn nghiêm ngặt trong phạm vi các cơ sở có {@code san.chu_san_id = ownerId}.
 */
@Service
public class OwnerPortalService {

    private static final Set<String> VALID_ADDON_CATEGORIES =
            Set.of("DRINK", "FOOD", "EQUIPMENT", "UTILITY", "COMBO");

    private final JdbcTemplate jdbc;
    private final ChuSanRepository chuSanRepository;
    private final RealtimeEventHub eventHub;

    public OwnerPortalService(JdbcTemplate jdbc, ChuSanRepository chuSanRepository) {
        this(jdbc, chuSanRepository, null);
    }

    @Autowired
    public OwnerPortalService(JdbcTemplate jdbc,
                              ChuSanRepository chuSanRepository,
                              RealtimeEventHub eventHub) {
        this.jdbc = jdbc;
        this.chuSanRepository = chuSanRepository;
        this.eventHub = eventHub;
    }

    // ------------------------------------------------------------------ Dashboard

    public Map<String, Object> dashboard(long ownerId) {
        ChuSan owner = chuSanRepository.findById(ownerId)
                .orElseThrow(() -> new BusinessException(ErrorCode.CHU_SAN_NOT_FOUND));

        LocalDate today = LocalDate.now(BookingSchedule.COURT_ZONE);
        LocalDate monthStart = today.withDayOfMonth(1);
        LocalDate weekStart = today.minusDays(6);

        int clubCount = queryInt("SELECT COUNT(*) FROM dbo.san WHERE chu_san_id = ?", ownerId);
        int todayBookings = queryInt("""
                SELECT COUNT(*) FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_date = ?
                  AND COALESCE(b.booking_status, 'CONFIRMED') NOT IN ('CANCELLED', 'EXPIRED')
                """, ownerId, Date.valueOf(today));
        long todayRevenue = queryLong("""
                SELECT COALESCE(SUM(CAST(b.total_price AS BIGINT)), 0) FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_date = ?
                  AND COALESCE(b.booking_status, 'CONFIRMED') NOT IN ('CANCELLED', 'EXPIRED')
                """, ownerId, Date.valueOf(today));
        long monthRevenue = queryLong("""
                SELECT COALESCE(SUM(CAST(b.total_price AS BIGINT)), 0) FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_date >= ? AND b.booking_date <= ?
                  AND COALESCE(b.booking_status, 'CONFIRMED') NOT IN ('CANCELLED', 'EXPIRED')
                """, ownerId, Date.valueOf(monthStart), Date.valueOf(today.plusDays(31)));
        int checkedInToday = queryInt("""
                SELECT COUNT(*) FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_date = ? AND COALESCE(b.trang_thai_check_in, 0) = 1
                """, ownerId, Date.valueOf(today));
        int pendingPaymentCount = queryInt("""
                SELECT COUNT(*) FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_status = 'PENDING_PAYMENT'
                """, ownerId);

        Map<String, Object> ratingStats = jdbc.query("""
                SELECT AVG(CAST(d.soSao AS FLOAT)) AS avg_star, COUNT(*) AS total_reviews
                FROM dbo.danhGia d
                JOIN dbo.san s ON s.id = d.san_id
                WHERE s.chu_san_id = ?
                """, (rs, row) -> {
            Double avg = rs.getObject("avg_star") == null ? null : Math.round(rs.getDouble("avg_star") * 10.0) / 10.0;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("averageRating", avg);
            m.put("totalReviews", rs.getInt("total_reviews"));
            return m;
        }, ownerId).stream().findFirst().orElse(Map.of("totalReviews", 0));

        // Doanh thu 7 ngày gần nhất
        Map<LocalDate, Map<String, Object>> byDay = new LinkedHashMap<>();
        for (int i = 0; i < 7; i++) {
            LocalDate d = weekStart.plusDays(i);
            Map<String, Object> entry = new LinkedHashMap<>();
            entry.put("date", d.toString());
            entry.put("bookings", 0);
            entry.put("revenue", 0L);
            byDay.put(d, entry);
        }
        jdbc.query("""
                SELECT b.booking_date, COUNT(*) AS cnt, COALESCE(SUM(CAST(b.total_price AS BIGINT)), 0) AS rev
                FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE s.chu_san_id = ? AND b.booking_date >= ? AND b.booking_date <= ?
                  AND COALESCE(b.booking_status, 'CONFIRMED') NOT IN ('CANCELLED', 'EXPIRED')
                GROUP BY b.booking_date
                """, rs -> {
            Date sqlDate = rs.getDate("booking_date");
            if (sqlDate != null) {
                Map<String, Object> entry = byDay.get(sqlDate.toLocalDate());
                if (entry != null) {
                    entry.put("bookings", rs.getInt("cnt"));
                    entry.put("revenue", rs.getLong("rev"));
                }
            }
        }, ownerId, Date.valueOf(weekStart), Date.valueOf(today));

        List<Map<String, Object>> recentBookings = listBookings(ownerId, null, null, null, 12);

        Map<String, Object> ownerMap = new LinkedHashMap<>();
        ownerMap.put("id", owner.getId());
        ownerMap.put("fullName", owner.getFullName());
        ownerMap.put("email", owner.getEmail());
        ownerMap.put("phone", owner.getPhone());
        ownerMap.put("diaChi", owner.getDiaChi());

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("owner", ownerMap);
        out.put("clubCount", clubCount);
        out.put("todayBookings", todayBookings);
        out.put("todayRevenue", todayRevenue);
        out.put("monthRevenue", monthRevenue);
        out.put("checkedInToday", checkedInToday);
        out.put("pendingPaymentCount", pendingPaymentCount);
        out.put("averageRating", ratingStats.get("averageRating"));
        out.put("totalReviews", ratingStats.get("totalReviews"));
        out.put("revenueSeries", new ArrayList<>(byDay.values()));
        out.put("recentBookings", recentBookings);
        return out;
    }

    // ------------------------------------------------------------------ Clubs

    public List<Map<String, Object>> listClubs(long ownerId) {
        return jdbc.query("""
                SELECT s.id, s.nameSan, s.diaChi, s.gioMoCua, s.chuThich, s.tienIch, s.images, s.hotline,
                       COALESCE(s.status, 1) AS status, s.latitude, s.longitude,
                       (SELECT COUNT(*) FROM dbo.sanField sf WHERE sf.sanId = s.id) AS fieldCount,
                       (SELECT COUNT(*) FROM dbo.court_addon ca WHERE ca.club_id = s.id AND ca.active = 1) AS activeAddonCount,
                       (SELECT COUNT(*) FROM dbo.booking b WHERE b.club_id = s.id) AS bookingCount,
                       (SELECT AVG(CAST(d.soSao AS FLOAT)) FROM dbo.danhGia d WHERE d.san_id = s.id) AS avgRating,
                       (SELECT COUNT(*) FROM dbo.danhGia d WHERE d.san_id = s.id) AS reviewCount
                FROM dbo.san s
                WHERE s.chu_san_id = ?
                ORDER BY s.id DESC
                """, (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", rs.getLong("id"));
            m.put("nameSan", rs.getString("nameSan"));
            m.put("diaChi", rs.getString("diaChi"));
            m.put("gioMoCua", rs.getString("gioMoCua"));
            m.put("chuThich", rs.getString("chuThich"));
            m.put("tienIch", rs.getString("tienIch"));
            m.put("images", rs.getString("images"));
            m.put("hotline", rs.getString("hotline"));
            m.put("status", rs.getInt("status"));
            m.put("latitude", rs.getObject("latitude") == null ? null : rs.getDouble("latitude"));
            m.put("longitude", rs.getObject("longitude") == null ? null : rs.getDouble("longitude"));
            m.put("fieldCount", rs.getInt("fieldCount"));
            m.put("activeAddonCount", rs.getInt("activeAddonCount"));
            m.put("bookingCount", rs.getInt("bookingCount"));
            m.put("avgRating", rs.getObject("avgRating") == null
                    ? null : Math.round(rs.getDouble("avgRating") * 10.0) / 10.0);
            m.put("reviewCount", rs.getInt("reviewCount"));
            return m;
        }, ownerId);
    }

    @Transactional
    public Map<String, Object> createClub(long ownerId, ClubPayload payload) {
        String name = requireNonBlank(payload.nameSan(), "Tên sân không được để trống");
        String address = requireNonBlank(payload.diaChi(), "Địa chỉ sân không được để trống");
        String hours = payload.gioMoCua() == null || payload.gioMoCua().isBlank()
                ? "05:00 - 23:00" : payload.gioMoCua().strip();
        int status = payload.status() == null ? 1 : payload.status();

        Long clubId = jdbc.queryForObject("""
                INSERT INTO dbo.san (nameSan, diaChi, gioMoCua, chuThich, tienIch, images, hotline, status, latitude, longitude, chu_san_id)
                OUTPUT INSERTED.id
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, Long.class,
                name, address, hours,
                emptyToNull(payload.chuThich()),
                emptyToNull(payload.tienIch()),
                emptyToNull(payload.images()),
                emptyToNull(payload.hotline()),
                status,
                payload.latitude(),
                payload.longitude(),
                ownerId);

        if (clubId != null) {
            // Tạo sẵn 1 sân con mặc định + khung giá cơ bản để sân có thể đặt ngay
            addFieldInternal(clubId, "Sân 1", "05:00 - 23:00", 120000L);
        }
        return listClubs(ownerId).stream()
                .filter(c -> clubId != null && clubId.equals(c.get("id")))
                .findFirst()
                .orElse(Map.of("id", clubId != null ? clubId : 0L));
    }

    @Transactional
    public Map<String, Object> updateClub(long ownerId, long clubId, ClubPayload payload) {
        requireOwnedClub(ownerId, clubId);
        String name = requireNonBlank(payload.nameSan(), "Tên sân không được để trống");
        String address = requireNonBlank(payload.diaChi(), "Địa chỉ sân không được để trống");
        String hours = payload.gioMoCua() == null || payload.gioMoCua().isBlank()
                ? "05:00 - 23:00" : payload.gioMoCua().strip();
        int status = payload.status() == null ? 1 : payload.status();

        jdbc.update("""
                UPDATE dbo.san
                SET nameSan = ?, diaChi = ?, gioMoCua = ?, chuThich = ?, tienIch = ?,
                    images = ?, hotline = ?, status = ?, latitude = COALESCE(?, latitude), longitude = COALESCE(?, longitude)
                WHERE id = ? AND chu_san_id = ?
                """,
                name, address, hours,
                emptyToNull(payload.chuThich()),
                emptyToNull(payload.tienIch()),
                emptyToNull(payload.images()),
                emptyToNull(payload.hotline()),
                status,
                payload.latitude(),
                payload.longitude(),
                clubId, ownerId);

        return listClubs(ownerId).stream()
                .filter(c -> Long.valueOf(clubId).equals(c.get("id")))
                .findFirst()
                .orElseThrow(() -> new BusinessException(ErrorCode.NOT_FOUND));
    }

    // ------------------------------------------------------------------ Bookings & Check-in

    public List<Map<String, Object>> listBookings(long ownerId,
                                                  Long clubId,
                                                  LocalDate bookingDate,
                                                  String status,
                                                  int limit) {
        if (clubId != null) {
            requireOwnedClub(ownerId, clubId);
        }
        StringBuilder sql = new StringBuilder("""
                SELECT TOP (?) b.id, b.club_id, s.nameSan, b.user_id,
                       COALESCE(u.fullName, N'Khách hàng') AS customerName,
                       COALESCE(u.phone, '') AS customerPhone,
                       b.booking_date, b.total_hour, b.total_price, b.payment_method,
                       COALESCE(b.trang_thai_check_in, 0) AS checkedIn,
                       b.checked_in_at,
                       b.owner_note,
                       COALESCE(b.booking_status, 'CONFIRMED') AS bookingStatus,
                       b.expires_at,
                       (SELECT TOP 1 p.status FROM dbo.payment_transaction p
                         WHERE p.booking_id = b.id ORDER BY p.id DESC) AS paymentStatus
                FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                LEFT JOIN dbo.users u ON u.id = b.user_id
                WHERE s.chu_san_id = ?
                """);
        List<Object> args = new ArrayList<>();
        args.add(Math.min(Math.max(limit, 1), 200));
        args.add(ownerId);

        if (clubId != null) {
            sql.append(" AND b.club_id = ?");
            args.add(clubId);
        }
        if (bookingDate != null) {
            sql.append(" AND b.booking_date = ?");
            args.add(Date.valueOf(bookingDate));
        }
        if (status != null && !status.isBlank() && !"ALL".equalsIgnoreCase(status)) {
            sql.append(" AND COALESCE(b.booking_status, 'CONFIRMED') = ?");
            args.add(status.trim().toUpperCase());
        }
        sql.append(" ORDER BY b.booking_date DESC, b.id DESC");

        List<Map<String, Object>> rows = jdbc.query(sql.toString(), (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            long id = rs.getLong("id");
            m.put("id", id);
            m.put("clubId", rs.getLong("club_id"));
            m.put("clubName", rs.getString("nameSan"));
            m.put("userId", rs.getLong("user_id"));
            m.put("customerName", rs.getString("customerName"));
            m.put("customerPhone", rs.getString("customerPhone"));
            Date bd = rs.getDate("booking_date");
            m.put("bookingDate", bd != null ? bd.toLocalDate().toString() : null);
            m.put("totalHour", rs.getInt("total_hour"));
            m.put("totalPrice", rs.getInt("total_price"));
            m.put("paymentMethod", rs.getString("payment_method"));
            m.put("checkedIn", rs.getInt("checkedIn") == 1);
            m.put("checkedInAt", rs.getTimestamp("checked_in_at") != null
                    ? rs.getTimestamp("checked_in_at").toLocalDateTime().toString() : null);
            m.put("ownerNote", rs.getString("owner_note"));
            m.put("bookingStatus", rs.getString("bookingStatus"));
            m.put("paymentStatus", rs.getString("paymentStatus"));
            m.put("slots", loadBookingSlots(id));
            return m;
        }, args.toArray());
        return rows;
    }

    @Transactional
    public Map<String, Object> checkInBooking(long ownerId, long bookingId) {
        Map<String, Object> target = requireOwnedBooking(ownerId, bookingId);
        String status = String.valueOf(target.get("bookingStatus"));
        if (Booking.STATUS_CANCELLED.equals(status) || Booking.STATUS_EXPIRED.equals(status)) {
            throw new BusinessException(ErrorCode.CONFLICT,
                    "Không thể check-in đơn đã hủy hoặc đã hết hạn.");
        }
        jdbc.update("UPDATE dbo.booking SET trang_thai_check_in = 1, checked_in_at = SYSUTCDATETIME(), booking_status = 'CONFIRMED' WHERE id = ?",
                bookingId);
        jdbc.update("UPDATE dbo.booking_detail SET trang_thai_check_in = 1 WHERE booking_id = ?",
                bookingId);
        target.put("checkedIn", true);
        target.put("bookingStatus", Booking.STATUS_CONFIRMED);
        return target;
    }

    @Transactional
    public Map<String, Object> updateBookingNote(long ownerId, long bookingId, String note) {
        Map<String, Object> target = requireOwnedBooking(ownerId, bookingId);
        String clean = emptyToNull(note);
        if (clean != null && clean.length() > 500) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Ghi chú tối đa 500 ký tự.");
        }
        jdbc.update("UPDATE dbo.booking SET owner_note = ? WHERE id = ?", clean, bookingId);
        target.put("ownerNote", clean);
        return target;
    }

    @Transactional
    public Map<String, Object> cancelBooking(long ownerId, long bookingId) {
        Map<String, Object> target = requireOwnedBooking(ownerId, bookingId);
        String status = String.valueOf(target.get("bookingStatus"));
        if (Booking.STATUS_CANCELLED.equals(status)) {
            return target;
        }
        jdbc.update("UPDATE dbo.booking SET booking_status = 'CANCELLED', expires_at = NULL WHERE id = ?",
                bookingId);
        target.put("bookingStatus", Booking.STATUS_CANCELLED);

        if (eventHub != null) {
            long clubId = ((Number) target.get("clubId")).longValue();
            String bookingDate = String.valueOf(target.getOrDefault("bookingDate", ""));
            eventHub.publishAfterCommit(
                    RealtimeEventHub.clubChannel(clubId),
                    "slot_update",
                    Map.of(
                            "action", "SLOT_RELEASED",
                            "clubId", clubId,
                            "bookingId", bookingId,
                            "bookingDate", bookingDate
                    ));
        }
        return target;
    }

    // ------------------------------------------------------------------ Sub-fields & Pricing

    public List<Map<String, Object>> getClubPricing(long ownerId, long clubId) {
        requireOwnedClub(ownerId, clubId);
        List<Map<String, Object>> fields = jdbc.query("""
                SELECT sf.sanFieldId, f.fieldId, f.fieldName
                FROM dbo.sanField sf
                JOIN dbo.field f ON f.fieldId = sf.fieldId
                WHERE sf.sanId = ?
                ORDER BY f.fieldName, sf.sanFieldId
                """, (rs, row) -> {
            long sanFieldId = rs.getLong("sanFieldId");
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("sanFieldId", sanFieldId);
            m.put("fieldId", rs.getLong("fieldId"));
            m.put("fieldName", rs.getString("fieldName"));
            m.put("timeSlots", loadTimeSlots(sanFieldId));
            return m;
        }, clubId);
        return fields;
    }

    @Transactional
    public Map<String, Object> addField(long ownerId, long clubId, AddFieldPayload payload) {
        requireOwnedClub(ownerId, clubId);
        String fieldName = requireNonBlank(payload.fieldName(), "Tên sân con không được để trống");
        String timeRange = payload.timeRange() == null || payload.timeRange().isBlank()
                ? "05:00 - 23:00" : payload.timeRange().strip();
        long price = payload.price() == null ? 120000L : payload.price();
        if (price < 0) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Đơn giá không hợp lệ");
        }
        long sanFieldId = addFieldInternal(clubId, fieldName, timeRange, price);
        return Map.of("sanFieldId", sanFieldId, "fieldName", fieldName);
    }

    @Transactional
    public Map<String, Object> addTimeSlot(long ownerId, long clubId, TimeSlotPayload payload) {
        requireOwnedClub(ownerId, clubId);
        if (payload.sanFieldId() == null) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Thiếu sanFieldId");
        }
        int owned = queryInt(
                "SELECT COUNT(*) FROM dbo.sanField WHERE sanFieldId = ? AND sanId = ?",
                payload.sanFieldId(), clubId);
        if (owned == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Sân con không thuộc cơ sở này");
        }
        String range = validateTimeRange(payload.timeRange());
        long price = validatePrice(payload.price());
        Long id = jdbc.queryForObject("""
                INSERT INTO dbo.timeSlot (sanFieldId, timeRange, price)
                OUTPUT INSERTED.timeSlotId
                VALUES (?, ?, ?)
                """, Long.class, payload.sanFieldId(), range, BigDecimal.valueOf(price));
        return Map.of("timeSlotId", id != null ? id : 0L, "timeRange", range, "price", price);
    }

    @Transactional
    public Map<String, Object> updateTimeSlot(long ownerId, long timeSlotId, TimeSlotPayload payload) {
        int owned = queryInt("""
                SELECT COUNT(*) FROM dbo.timeSlot ts
                JOIN dbo.sanField sf ON sf.sanFieldId = ts.sanFieldId
                JOIN dbo.san s ON s.id = sf.sanId
                WHERE ts.timeSlotId = ? AND s.chu_san_id = ?
                """, timeSlotId, ownerId);
        if (owned == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Không có quyền sửa khung giá này");
        }
        String range = validateTimeRange(payload.timeRange());
        long price = validatePrice(payload.price());
        jdbc.update("UPDATE dbo.timeSlot SET timeRange = ?, price = ? WHERE timeSlotId = ?",
                range, BigDecimal.valueOf(price), timeSlotId);
        return Map.of("timeSlotId", timeSlotId, "timeRange", range, "price", price);
    }

    @Transactional
    public void deleteTimeSlot(long ownerId, long timeSlotId) {
        int owned = queryInt("""
                SELECT COUNT(*) FROM dbo.timeSlot ts
                JOIN dbo.sanField sf ON sf.sanFieldId = ts.sanFieldId
                JOIN dbo.san s ON s.id = sf.sanId
                WHERE ts.timeSlotId = ? AND s.chu_san_id = ?
                """, timeSlotId, ownerId);
        if (owned == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Không có quyền xóa khung giá này");
        }
        jdbc.update("DELETE FROM dbo.timeSlot WHERE timeSlotId = ?", timeSlotId);
    }

    // ------------------------------------------------------------------ Add-ons

    public List<Map<String, Object>> listAddons(long ownerId, long clubId) {
        requireOwnedClub(ownerId, clubId);
        return jdbc.query("""
                SELECT id, club_id, name, category, unit, unit_price, active
                FROM dbo.court_addon
                WHERE club_id = ?
                ORDER BY active DESC, category, name
                """, (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", rs.getLong("id"));
            m.put("clubId", rs.getLong("club_id"));
            m.put("name", rs.getString("name"));
            m.put("category", rs.getString("category"));
            m.put("unit", rs.getString("unit"));
            m.put("unitPrice", rs.getInt("unit_price"));
            m.put("active", rs.getBoolean("active"));
            return m;
        }, clubId);
    }

    @Transactional
    public Map<String, Object> createAddon(long ownerId, long clubId, AddonPayload payload) {
        requireOwnedClub(ownerId, clubId);
        String name = requireNonBlank(payload.name(), "Tên dịch vụ không được để trống");
        String category = validateAddonCategory(payload.category());
        String unit = requireNonBlank(payload.unit(), "Đơn vị tính không được để trống");
        int price = validateAddonPrice(payload.unitPrice());
        boolean active = payload.active() == null || payload.active();

        Long id = jdbc.queryForObject("""
                INSERT INTO dbo.court_addon (club_id, name, category, unit, unit_price, active)
                OUTPUT INSERTED.id
                VALUES (?, ?, ?, ?, ?, ?)
                """, Long.class, clubId, name, category, unit, price, active ? 1 : 0);

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("id", id);
        out.put("clubId", clubId);
        out.put("name", name);
        out.put("category", category);
        out.put("unit", unit);
        out.put("unitPrice", price);
        out.put("active", active);
        return out;
    }

    @Transactional
    public Map<String, Object> updateAddon(long ownerId, long addonId, AddonPayload payload) {
        Long clubId = jdbc.query("""
                SELECT ca.club_id FROM dbo.court_addon ca
                JOIN dbo.san s ON s.id = ca.club_id
                WHERE ca.id = ? AND s.chu_san_id = ?
                """, (rs, row) -> rs.getLong(1), addonId, ownerId).stream().findFirst().orElse(null);
        if (clubId == null) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Không có quyền sửa dịch vụ này");
        }
        String name = requireNonBlank(payload.name(), "Tên dịch vụ không được để trống");
        String category = validateAddonCategory(payload.category());
        String unit = requireNonBlank(payload.unit(), "Đơn vị tính không được để trống");
        int price = validateAddonPrice(payload.unitPrice());
        boolean active = payload.active() == null || payload.active();

        jdbc.update("""
                UPDATE dbo.court_addon
                SET name = ?, category = ?, unit = ?, unit_price = ?, active = ?
                WHERE id = ?
                """, name, category, unit, price, active ? 1 : 0, addonId);

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("id", addonId);
        out.put("clubId", clubId);
        out.put("name", name);
        out.put("category", category);
        out.put("unit", unit);
        out.put("unitPrice", price);
        out.put("active", active);
        return out;
    }

    @Transactional
    public void deleteAddon(long ownerId, long addonId) {
        int owned = queryInt("""
                SELECT COUNT(*) FROM dbo.court_addon ca
                JOIN dbo.san s ON s.id = ca.club_id
                WHERE ca.id = ? AND s.chu_san_id = ?
                """, addonId, ownerId);
        if (owned == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN, "Không có quyền xóa dịch vụ này");
        }
        jdbc.update("DELETE FROM dbo.court_addon WHERE id = ?", addonId);
    }

    // ------------------------------------------------------------------ Reviews

    public List<Map<String, Object>> listReviews(long ownerId, Long clubId) {
        if (clubId != null) {
            requireOwnedClub(ownerId, clubId);
        }
        StringBuilder sql = new StringBuilder("""
                SELECT TOP 100 d.id, d.san_id, s.nameSan, d.soSao, d.binhLuan, d.ngayTao,
                       d.owner_reply, d.owner_replied_at,
                       COALESCE(u.fullName, N'Khách hàng') AS reviewerName
                FROM dbo.danhGia d
                JOIN dbo.san s ON s.id = d.san_id
                LEFT JOIN dbo.users u ON u.id = d.user_id
                WHERE s.chu_san_id = ?
                """);
        List<Object> args = new ArrayList<>();
        args.add(ownerId);
        if (clubId != null) {
            sql.append(" AND d.san_id = ?");
            args.add(clubId);
        }
        sql.append(" ORDER BY d.ngayTao DESC, d.id DESC");

        return jdbc.query(sql.toString(), (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", rs.getLong("id"));
            m.put("clubId", rs.getLong("san_id"));
            m.put("clubName", rs.getString("nameSan"));
            m.put("soSao", rs.getInt("soSao"));
            m.put("binhLuan", rs.getString("binhLuan"));
            m.put("reviewerName", rs.getString("reviewerName"));
            m.put("ngayTao", rs.getTimestamp("ngayTao") != null
                    ? rs.getTimestamp("ngayTao").toLocalDateTime().toString() : null);
            m.put("ownerReply", rs.getString("owner_reply"));
            m.put("ownerRepliedAt", rs.getTimestamp("owner_replied_at") != null
                    ? rs.getTimestamp("owner_replied_at").toLocalDateTime().toString() : null);
            return m;
        }, args.toArray());
    }

    @Transactional
    public Map<String, Object> replyReview(long ownerId, long reviewId, String rawReply) {
        String reply = requireNonBlank(rawReply, "Nội dung phản hồi không được để trống");
        if (reply.length() > 1000) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Phản hồi tối đa 1.000 ký tự.");
        }
        int owned = queryInt("""
                SELECT COUNT(*) FROM dbo.danhGia d
                JOIN dbo.san s ON s.id = d.san_id
                WHERE d.id = ? AND s.chu_san_id = ?
                """, reviewId, ownerId);
        if (owned == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền phản hồi đánh giá này.");
        }
        jdbc.update("""
                UPDATE dbo.danhGia
                SET owner_reply = ?, owner_replied_at = SYSUTCDATETIME()
                WHERE id = ?
                """, reply, reviewId);
        return Map.of("id", reviewId, "ownerReply", reply);
    }

    // ------------------------------------------------------------------ Helpers

    private long addFieldInternal(long clubId, String fieldName, String timeRange, long price) {
        Long fieldId = jdbc.query(
                "SELECT TOP 1 fieldId FROM dbo.field WHERE fieldName = ?",
                (rs, row) -> rs.getLong(1), fieldName).stream().findFirst().orElse(null);
        if (fieldId == null) {
            fieldId = jdbc.queryForObject(
                    "INSERT INTO dbo.field (fieldName) OUTPUT INSERTED.fieldId VALUES (?)",
                    Long.class, fieldName);
        }
        Long existingSanField = jdbc.query(
                "SELECT TOP 1 sanFieldId FROM dbo.sanField WHERE sanId = ? AND fieldId = ?",
                (rs, row) -> rs.getLong(1), clubId, fieldId).stream().findFirst().orElse(null);
        if (existingSanField != null) {
            throw new BusinessException(ErrorCode.CONFLICT,
                    "Cơ sở đã có sân con '" + fieldName + "'.");
        }
        Long sanFieldId = jdbc.queryForObject(
                "INSERT INTO dbo.sanField (sanId, fieldId) OUTPUT INSERTED.sanFieldId VALUES (?, ?)",
                Long.class, clubId, fieldId);
        if (sanFieldId != null && timeRange != null && !timeRange.isBlank()) {
            jdbc.update("INSERT INTO dbo.timeSlot (sanFieldId, timeRange, price) VALUES (?, ?, ?)",
                    sanFieldId, validateTimeRange(timeRange), BigDecimal.valueOf(price));
        }
        return sanFieldId != null ? sanFieldId : 0L;
    }

    private List<Map<String, Object>> loadTimeSlots(long sanFieldId) {
        return jdbc.query("""
                SELECT timeSlotId, timeRange, price
                FROM dbo.timeSlot
                WHERE sanFieldId = ?
                ORDER BY timeRange, timeSlotId
                """, (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("timeSlotId", rs.getLong("timeSlotId"));
            m.put("sanFieldId", sanFieldId);
            m.put("timeRange", rs.getString("timeRange"));
            BigDecimal p = rs.getBigDecimal("price");
            m.put("price", p != null ? p.longValue() : 0L);
            return m;
        }, sanFieldId);
    }

    private List<Map<String, Object>> loadBookingSlots(long bookingId) {
        return jdbc.query("""
                SELECT field_id, time_start, time_end, price
                FROM dbo.booking_detail
                WHERE booking_id = ?
                ORDER BY time_start, id
                """, (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("fieldId", rs.getString("field_id"));
            Time s = rs.getTime("time_start");
            Time e = rs.getTime("time_end");
            m.put("timeStart", s != null ? s.toLocalTime().toString() : null);
            m.put("timeEnd", e != null ? e.toLocalTime().toString() : null);
            m.put("price", rs.getInt("price"));
            return m;
        }, bookingId);
    }

    private void requireOwnedClub(long ownerId, long clubId) {
        int count = queryInt("SELECT COUNT(*) FROM dbo.san WHERE id = ? AND chu_san_id = ?", clubId, ownerId);
        if (count == 0) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền quản lý cơ sở sân này.");
        }
    }

    private Map<String, Object> requireOwnedBooking(long ownerId, long bookingId) {
        return jdbc.query("""
                SELECT b.id, b.club_id, s.nameSan, b.booking_date,
                       COALESCE(b.trang_thai_check_in, 0) AS checkedIn,
                       b.checked_in_at, b.owner_note,
                       COALESCE(b.booking_status, 'CONFIRMED') AS bookingStatus
                FROM dbo.booking b
                JOIN dbo.san s ON s.id = b.club_id
                WHERE b.id = ? AND s.chu_san_id = ?
                """, (rs, row) -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", rs.getLong("id"));
            m.put("clubId", rs.getLong("club_id"));
            m.put("clubName", rs.getString("nameSan"));
            Date bd = rs.getDate("booking_date");
            m.put("bookingDate", bd != null ? bd.toLocalDate().toString() : "");
            m.put("checkedIn", rs.getInt("checkedIn") == 1);
            m.put("checkedInAt", rs.getTimestamp("checked_in_at") != null
                    ? rs.getTimestamp("checked_in_at").toLocalDateTime().toString() : null);
            m.put("ownerNote", rs.getString("owner_note"));
            m.put("bookingStatus", rs.getString("bookingStatus"));
            return m;
        }, bookingId, ownerId).stream().findFirst().orElseThrow(() ->
                new BusinessException(ErrorCode.FORBIDDEN,
                        "Không tìm thấy đơn đặt sân trong phạm vi quản lý của bạn."));
    }

    private int queryInt(String sql, Object... args) {
        Integer v = jdbc.queryForObject(sql, Integer.class, args);
        return v != null ? v : 0;
    }

    private long queryLong(String sql, Object... args) {
        Long v = jdbc.queryForObject(sql, Long.class, args);
        return v != null ? v : 0L;
    }

    private static String requireNonBlank(String value, String message) {
        if (value == null || value.isBlank()) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, message);
        }
        return value.strip();
    }

    private static String emptyToNull(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return value.strip();
    }

    private static String validateTimeRange(String raw) {
        String s = requireNonBlank(raw, "Khung giờ không được để trống (vd: 05:00 - 17:00)");
        if (!s.matches("^(?:[01]\\d|2[0-3]):[0-5]\\d\\s*-\\s*(?:[01]\\d|2[0-3]):[0-5]\\d$")) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Khung giờ phải đúng định dạng HH:mm - HH:mm (vd: 05:00 - 17:00)");
        }
        return s.replaceAll("\\s*-\\s*", " - ");
    }

    private static long validatePrice(Long price) {
        if (price == null || price < 0 || price > 50_000_000L) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Đơn giá không hợp lệ");
        }
        return price;
    }

    private static String validateAddonCategory(String raw) {
        String cat = raw == null ? "DRINK" : raw.strip().toUpperCase();
        if (!VALID_ADDON_CATEGORIES.contains(cat)) {
            throw new BusinessException(ErrorCode.BAD_REQUEST,
                    "Nhóm dịch vụ phải thuộc: DRINK, FOOD, EQUIPMENT, UTILITY, COMBO");
        }
        return cat;
    }

    private static int validateAddonPrice(Integer price) {
        if (price == null || price < 0 || price > 50_000_000) {
            throw new BusinessException(ErrorCode.BAD_REQUEST, "Giá dịch vụ không hợp lệ");
        }
        return price;
    }

    // ------------------------------------------------------------------ Payloads

    public record ClubPayload(
            String nameSan,
            String diaChi,
            String gioMoCua,
            String chuThich,
            String tienIch,
            String images,
            String hotline,
            Integer status,
            Double latitude,
            Double longitude
    ) {}

    public record AddFieldPayload(
            String fieldName,
            String timeRange,
            Long price
    ) {}

    public record TimeSlotPayload(
            Long sanFieldId,
            String timeRange,
            Long price
    ) {}

    public record AddonPayload(
            String name,
            String category,
            String unit,
            Integer unitPrice,
            Boolean active
    ) {}
}
