package com.example.demo.event;

import com.example.demo.entity.Booking;

/**
 * Sự kiện phát ra khi đơn thanh toán online quá hạn giữ chỗ TTL và slot được giải phóng.
 */
public class BookingExpiredEvent {
    private final Booking booking;

    public BookingExpiredEvent(Booking booking) {
        this.booking = booking;
    }

    public Booking getBooking() {
        return booking;
    }
}
