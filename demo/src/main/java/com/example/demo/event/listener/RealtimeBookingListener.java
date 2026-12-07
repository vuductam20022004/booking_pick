package com.example.demo.event.listener;

import com.example.demo.entity.Booking;
import com.example.demo.event.BookingCreatedEvent;
import com.example.demo.event.BookingExpiredEvent;
import com.example.demo.service.RealtimeEventHub;
import com.example.demo.service.SlotPresenceService;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.util.Map;

/**
 * Phát sự kiện SSE cập nhật lưới giờ trống ngay khi đơn được đặt hoặc hết hạn giữ chỗ.
 */
@Component
public class RealtimeBookingListener {

    private final RealtimeEventHub eventHub;
    private final SlotPresenceService slotPresenceService;

    public RealtimeBookingListener(RealtimeEventHub eventHub,
                                   SlotPresenceService slotPresenceService) {
        this.eventHub = eventHub;
        this.slotPresenceService = slotPresenceService;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onBookingCreated(BookingCreatedEvent event) {
        Booking booking = event.getBooking();
        if (booking == null || booking.getClubId() == null) {
            return;
        }
        if (booking.getBookingDate() != null) {
            slotPresenceService.releaseBookedSlots(booking.getClubId(), booking.getBookingDate());
        }
        eventHub.publish(
                RealtimeEventHub.clubChannel(booking.getClubId()),
                "slot_update",
                Map.of(
                        "action", "SLOT_LOCKED",
                        "clubId", booking.getClubId(),
                        "bookingId", booking.getId() != null ? booking.getId() : 0L,
                        "bookingDate", booking.getBookingDate() != null
                                ? booking.getBookingDate().toString() : ""
                ));
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onBookingExpired(BookingExpiredEvent event) {
        Booking booking = event.getBooking();
        if (booking == null || booking.getClubId() == null) {
            return;
        }
        eventHub.publish(
                RealtimeEventHub.clubChannel(booking.getClubId()),
                "slot_update",
                Map.of(
                        "action", "SLOT_RELEASED",
                        "clubId", booking.getClubId(),
                        "bookingId", booking.getId() != null ? booking.getId() : 0L,
                        "bookingDate", booking.getBookingDate() != null
                                ? booking.getBookingDate().toString() : ""
                ));
    }
}
