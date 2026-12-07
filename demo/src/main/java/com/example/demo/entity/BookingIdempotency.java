package com.example.demo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;

/**
 * Ghi nhớ "khoá idempotency đã tạo ra đơn nào" (bảng booking_idempotency).
 *
 * <p>Vì sao cần: client mất mạng giữa chừng rồi bấm lại, hoặc AI agent retry
 * khi timeout — nếu không có khoá này thì mỗi lần thử là MỘT ĐƠN MỚI, khách
 * bị đặt trùng và bị tính tiền hai lần.
 *
 * <p>Client sinh khoá (UUID) một lần cho mỗi lần bấm "đặt", gửi qua header
 * {@code Idempotency-Key}. Gửi lại cùng khoá sẽ nhận lại đúng đơn cũ.
 */
@Entity
@Table(name = "booking_idempotency")
@Getter
@Setter
@NoArgsConstructor
public class BookingIdempotency {

    /** Khoá do client sinh. */
    @Id
    @Column(name = "idempotency_key", length = 100, nullable = false)
    private String idempotencyKey;

    @Column(name = "booking_id", nullable = false)
    private Long bookingId;

    /** Chủ nhân của khoá — chặn user A dùng lại khoá của user B. */
    @Column(name = "user_id", nullable = false)
    private Long userId;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();

    public BookingIdempotency(String idempotencyKey, Long bookingId, Long userId) {
        this.idempotencyKey = idempotencyKey;
        this.bookingId = bookingId;
        this.userId = userId;
        this.createdAt = LocalDateTime.now();
    }
}
