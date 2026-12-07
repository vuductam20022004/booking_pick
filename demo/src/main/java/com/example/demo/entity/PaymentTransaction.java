package com.example.demo.entity;

import com.example.demo.common.PaymentStatus;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;

/**
 * Một lần thanh toán MoMo (bảng payment_transaction).
 *
 * <p>Đây là nguồn sự thật về việc đơn đã trả tiền hay chưa. Bảng
 * {@code booking} không bị thay đổi gì.
 */
@Entity
@Table(name = "payment_transaction")
@Getter
@Setter
@NoArgsConstructor
public class PaymentTransaction {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "id")
    private Long id;

    /**
     * Mã đơn gửi sang MoMo, đồng thời là khoá tra cứu của app.
     *
     * <p>App Flutter sinh chuỗi dạng {@code BOOK_<bookingId>_<timestamp>} nên
     * giá trị này đã unique cho mỗi lần thanh toán — MoMo không nhận trùng
     * orderId nên không được dùng thẳng booking id.
     */
    @Column(name = "momo_order_id", nullable = false, length = 100, unique = true)
    private String momoOrderId;

    @Column(name = "momo_request_id", nullable = false, length = 100)
    private String momoRequestId;

    /** Id đơn đặt sân, tách ra từ {@link #momoOrderId}. Null nếu không parse được. */
    @Column(name = "booking_id")
    private Long bookingId;

    @Column(name = "amount", nullable = false)
    private Long amount;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private PaymentStatus status = PaymentStatus.PENDING;

    /** Mã kết quả MoMo trả về; 0 = thành công. */
    @Column(name = "result_code")
    private Integer resultCode;

    @Column(name = "message", length = 500)
    private String message;

    /** Mã giao dịch bên MoMo, dùng khi đối soát. */
    @Column(name = "momo_trans_id", length = 50)
    private String momoTransId;

    @Column(name = "pay_url", length = 1000)
    private String payUrl;

    @Column(name = "deeplink", length = 1000)
    private String deeplink;

    @Column(name = "qr_code_url", length = 1000)
    private String qrCodeUrl;

    @Column(name = "created_at", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt = LocalDateTime.now();

    @PreUpdate
    void onUpdate() {
        this.updatedAt = LocalDateTime.now();
    }

    public boolean isPaid() {
        return status == PaymentStatus.PAID;
    }
}
