package com.example.demo.service;

import com.example.demo.entity.Notification;
import com.example.demo.entity.NotificationOutbox;
import com.example.demo.entity.User;
import com.example.demo.repository.NotificationOutboxRepository;
import com.example.demo.repository.NotificationRepository;
import com.example.demo.service.iservice.INotificationService;
import com.example.demo.utils.StringUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Lưu thông báo vào bảng {@code notifications} để hiển thị trong app và ghi
 * bản ghi {@code notification_outbox} để worker gửi FCM bất đồng bộ có retry.
 */
@Service
public class NotificationServiceImpl implements INotificationService {

    private static final Logger log = LoggerFactory.getLogger(NotificationServiceImpl.class);

    private final NotificationRepository notificationRepository;
    private final NotificationOutboxRepository outboxRepository;

    public NotificationServiceImpl(NotificationRepository notificationRepository,
                                   NotificationOutboxRepository outboxRepository) {
        this.notificationRepository = notificationRepository;
        this.outboxRepository = outboxRepository;
    }

    @Override
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void createAndSendNotification(User user, String title, String message, String type, Long relatedId) {
        // 1. Lưu thông báo trong app
        Notification notification = new Notification(title, message, user, type, relatedId);
        notificationRepository.save(notification);

        // 2. Xếp hàng gửi FCM qua Outbox nếu user đã đăng ký thiết bị
        if (StringUtils.isBlank(user.getFcmToken())) {
            log.debug("User {} chua co FCM token, chi luu thong bao vao DB", user.getId());
            return;
        }

        outboxRepository.save(new NotificationOutbox(
                user.getId(), title, message, type, relatedId));
        log.info("Da luu thong bao va dua vao outbox FCM cho User: {}", user.getId());
    }
}
