package com.example.demo.event.listener;

import com.example.demo.common.Constants;
import com.example.demo.entity.Booking;
import com.example.demo.entity.User;
import com.example.demo.event.BookingCreatedEvent;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.INotificationService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Gửi thông báo "Đặt sân thành công" sau khi transaction lưu đơn đã commit.
 */
@Component
public class BookingNotificationListener {

    private static final Logger log = LoggerFactory.getLogger(BookingNotificationListener.class);

    private final UserRepository userRepository;
    private final INotificationService notificationService;

    public BookingNotificationListener(UserRepository userRepository,
                                       INotificationService notificationService) {
        this.userRepository = userRepository;
        this.notificationService = notificationService;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onBookingCreated(BookingCreatedEvent event) {
        Booking booking = event.getBooking();

        // Lỗi gửi thông báo KHÔNG được làm rollback đơn hàng đã lưu.
        try {
            User user = userRepository.findById(booking.getUserId()).orElse(null);
            if (user == null) {
                log.warn("Khong tim thay User voi ID: {}", booking.getUserId());
                return;
            }

            String title = "Đặt sân thành công!";
            String message = "Bạn vừa đặt sân và đang chờ chủ sân xác nhận! (Mã đơn: "
                    + booking.getId() + ")";

            notificationService.createAndSendNotification(
                    user,
                    title,
                    message,
                    Constants.NotificationType.BOOKING_CUSTOMER,
                    booking.getId());
        } catch (Exception e) {
            log.error("Loi gui thong bao cho booking {}", booking.getId(), e);
        }
    }
}
