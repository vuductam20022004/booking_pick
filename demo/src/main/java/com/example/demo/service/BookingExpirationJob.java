package com.example.demo.service;

import com.example.demo.entity.Booking;
import com.example.demo.event.BookingExpiredEvent;
import com.example.demo.repository.BookingRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;

/**
 * Job nền tự động chuyển các đơn thanh toán online quá hạn giữ chỗ (TTL 15 phút)
 * sang trạng thái EXPIRED để nhả slot trống cho người chơi khác.
 */
@Component
public class BookingExpirationJob {

    private static final Logger log = LoggerFactory.getLogger(BookingExpirationJob.class);

    private final BookingRepository bookingRepository;
    private final ApplicationEventPublisher eventPublisher;

    public BookingExpirationJob(BookingRepository bookingRepository,
                                ApplicationEventPublisher eventPublisher) {
        this.bookingRepository = bookingRepository;
        this.eventPublisher = eventPublisher;
    }

    @Scheduled(fixedDelay = 60_000L)
    @Transactional
    public int expireOverdueHolds() {
        LocalDateTime now = LocalDateTime.now(BookingSchedule.COURT_ZONE);
        List<Booking> overdue = bookingRepository.findExpiredPendingBookings(now);
        if (overdue.isEmpty()) {
            return 0;
        }
        for (Booking booking : overdue) {
            booking.setStatus(Booking.STATUS_EXPIRED);
            bookingRepository.save(booking);
            eventPublisher.publishEvent(new BookingExpiredEvent(booking));
        }
        log.info("Da het han giu cho va giai phong slot cho {} don qua han", overdue.size());
        return overdue.size();
    }
}
