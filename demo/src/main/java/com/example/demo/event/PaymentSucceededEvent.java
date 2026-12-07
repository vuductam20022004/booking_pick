package com.example.demo.event;

/**
 * Phát ra khi MoMo xác nhận một giao dịch đã trả tiền thành công.
 *
 * <p>Nhờ event này mà {@code PaymentServiceImpl} không cần biết tới
 * NotificationService / UserRepository — việc gửi thông báo nằm ở
 * {@link com.example.demo.event.listener.PaymentNotificationListener}.
 */
public class PaymentSucceededEvent {

    private final String momoOrderId;

    /** Có thể null nếu mã đơn không đúng định dạng BOOK_&lt;id&gt;_&lt;timestamp&gt;. */
    private final Long bookingId;

    private final Long amount;

    public PaymentSucceededEvent(String momoOrderId, Long bookingId, Long amount) {
        this.momoOrderId = momoOrderId;
        this.bookingId = bookingId;
        this.amount = amount;
    }

    public String getMomoOrderId() {
        return momoOrderId;
    }

    public Long getBookingId() {
        return bookingId;
    }

    public Long getAmount() {
        return amount;
    }
}
