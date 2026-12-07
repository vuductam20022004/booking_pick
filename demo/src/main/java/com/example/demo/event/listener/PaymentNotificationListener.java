package com.example.demo.event.listener;

import com.example.demo.common.Constants;
import com.example.demo.entity.Booking;
import com.example.demo.entity.User;
import com.example.demo.event.PaymentSucceededEvent;
import com.example.demo.repository.BookingRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.INotificationService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

import java.text.NumberFormat;
import java.util.Locale;

/**
 * Gửi thông báo "Thanh toán thành công" sau khi giao dịch thanh toán commit.
 */
@Component
public class PaymentNotificationListener {

    private static final Logger log = LoggerFactory.getLogger(PaymentNotificationListener.class);

    private final BookingRepository bookingRepository;
    private final UserRepository userRepository;
    private final INotificationService notificationService;

    public PaymentNotificationListener(BookingRepository bookingRepository,
                                       UserRepository userRepository,
                                       INotificationService notificationService) {
        this.bookingRepository = bookingRepository;
        this.userRepository = userRepository;
        this.notificationService = notificationService;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onPaymentSucceeded(PaymentSucceededEvent event) {
        // Lỗi gửi thông báo KHÔNG được làm rollback việc ghi nhận đã thanh toán.
        try {
            if (event.getBookingId() == null) {
                log.warn("Giao dich {} khong gan voi booking nao, bo qua thong bao",
                        event.getMomoOrderId());
                return;
            }

            Booking booking = bookingRepository.findById(event.getBookingId()).orElse(null);
            if (booking == null) {
                log.warn("Khong tim thay booking {} de gui thong bao thanh toan",
                        event.getBookingId());
                return;
            }

            User user = userRepository.findById(booking.getUserId()).orElse(null);
            if (user == null) {
                log.warn("Khong tim thay user {} cua booking {}",
                        booking.getUserId(), booking.getId());
                return;
            }

            String title = "Thanh toán thành công!";
            String message = "Bạn đã thanh toán " + formatVnd(event.getAmount())
                    + " cho đơn đặt sân #" + booking.getId() + ".";

            notificationService.createAndSendNotification(
                    user,
                    title,
                    message,
                    Constants.NotificationType.PAYMENT_SUCCESS,
                    booking.getId());
        } catch (Exception e) {
            log.error("Loi gui thong bao thanh toan cho giao dich {}", event.getMomoOrderId(), e);
        }
    }

    private String formatVnd(Long amount) {
        if (amount == null) {
            return "";
        }
        return NumberFormat.getInstance(new Locale("vi", "VN")).format(amount) + "đ";
    }
}
