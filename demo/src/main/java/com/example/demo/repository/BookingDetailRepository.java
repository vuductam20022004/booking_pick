package com.example.demo.repository;

import com.example.demo.entity.BookingDetail;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;

@Repository
public interface BookingDetailRepository extends JpaRepository<BookingDetail, Long> {

    @Query("""
            select d from BookingDetail d
            where d.booking.clubId = :clubId
              and d.booking.bookingDate = :day
              and coalesce(d.booking.status, 'CONFIRMED') not in ('EXPIRED', 'CANCELLED')
              and not (coalesce(d.booking.status, 'CONFIRMED') = 'PENDING_PAYMENT' and d.booking.expiresAt is not null and d.booking.expiresAt <= :now)
            """)
    List<BookingDetail> findForCourtDay(@Param("clubId") Long clubId,
                                        @Param("day") LocalDate day,
                                        @Param("now") LocalDateTime now);

    @Query(value = """
            SELECT DISTINCT CONVERT(varchar(10), b.booking_date, 23)
            FROM booking_detail d JOIN booking b ON b.id = d.booking_id
            WHERE b.club_id = :clubId AND b.booking_date IN (:dates)
              AND COALESCE(b.booking_status, 'CONFIRMED') NOT IN ('EXPIRED', 'CANCELLED')
              AND NOT (COALESCE(b.booking_status, 'CONFIRMED') = 'PENDING_PAYMENT' AND b.expires_at IS NOT NULL AND b.expires_at <= :now)
              AND LOWER(d.field_id) = LOWER(:field)
              AND d.time_start < CAST(:end AS time) AND CAST(:start AS time) < d.time_end
            """, nativeQuery = true)
    List<String> findConflictingDates(@Param("clubId") Long clubId, @Param("field") String field,
                                      @Param("dates") List<LocalDate> dates,
                                      @Param("start") LocalTime start, @Param("end") LocalTime end,
                                      @Param("now") LocalDateTime now);

    /**
     * Các khung giờ đang được giữ chỗ hoặc đã xác nhận của một sân, dùng để khoá slot trên app.
     * Tự động bỏ qua các đơn đã huỷ hoặc đơn thanh toán online quá hạn TTL.
     */
    @Query(value = "SELECT booking_date, field_id, time_start, time_end "
            + "FROM booking_detail "
            + "JOIN booking ON booking_detail.booking_id = booking.id "
            + "WHERE booking.club_id = :idClub "
            + "AND COALESCE(booking.booking_status, 'CONFIRMED') NOT IN ('EXPIRED', 'CANCELLED') "
            + "AND NOT (COALESCE(booking.booking_status, 'CONFIRMED') = 'PENDING_PAYMENT' AND booking.expires_at IS NOT NULL AND booking.expires_at <= :now)",
            nativeQuery = true)
    @NonNull
    List<Map<String, Object>> findReservedSlotsByClub(@Param("idClub") Long idClub,
                                                      @Param("now") LocalDateTime now);

    /**
     * Lịch sử đặt sân của một người dùng, kèm thông tin sân và chủ sân.
     */
    @Query(value = "SELECT b.booking_date, bd.field_id, bd.time_start, bd.time_end, bd.id AS ma_dat_lich, "
            + "s.nameSan, s.diaChi, s.id AS id_san, "
            + "c.fullName AS name_chu_san, c.phone AS phone_chu_san, c.id AS chu_san_id, "
            + "u.fullName AS name_nguoi_dat, u.phone AS phone_nguoi_dat, u.id AS id_nguoi_dung, "
            + "bd.trang_thai_check_in, CASE WHEN EXISTS ("
            + "SELECT 1 FROM payment_transaction p WHERE p.booking_id = b.id AND p.status = :paidStatus"
            + ") THEN 1 ELSE 0 END AS can_review, b.id AS booking_id "
            + "FROM booking_detail bd "
            + "JOIN booking b ON bd.booking_id = b.id "
            + "JOIN san s ON b.club_id = s.id "
            + "JOIN chuSan c ON s.chu_san_id = c.id "
            + "JOIN users u ON u.id = b.user_id "
            + "WHERE b.user_id = :userId "
            + "ORDER BY b.booking_date DESC, bd.time_start",
            nativeQuery = true)
    @NonNull
    List<Object[]> findBookingDetailsByUserId(@Param("userId") Long userId,
                                             @Param("paidStatus") String paidStatus);
}
