package com.example.demo.event;

import com.example.demo.entity.Booking;

/**
 * Phát ra sau khi một đơn đặt sân được lưu thành công.
 *
 * <p>Nhờ event này mà {@code BookingServiceImpl} không còn phải tự biết
 * đến NotificationService / UserRepository; việc gửi thông báo nằm ở
 * {@link com.example.demo.event.listener.BookingNotificationListener}.
 */
public class BookingCreatedEvent {

    private final Booking booking;

    public BookingCreatedEvent(Booking booking) {
        this.booking = booking;
    }

    public Booking getBooking() {
        return booking;
    }
}
