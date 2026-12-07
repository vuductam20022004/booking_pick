package com.example.demo.service;

import com.example.demo.common.Constants;
import com.example.demo.entity.NotificationOutbox;
import com.example.demo.entity.User;
import com.example.demo.repository.NotificationOutboxRepository;
import com.example.demo.repository.UserRepository;
import com.example.demo.service.iservice.IFcmService;
import com.example.demo.utils.StringUtils;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Worker nền quét bảng {@code notification_outbox} và đẩy FCM với backoff.
 */
@Component
public class NotificationOutboxWorker {

    static final int MAX_ATTEMPTS = 5;
    private static final Logger log = LoggerFactory.getLogger(NotificationOutboxWorker.class);

    private final NotificationOutboxRepository outboxRepository;
    private final UserRepository userRepository;
    private final IFcmService fcmService;

    public NotificationOutboxWorker(NotificationOutboxRepository outboxRepository,
                                    UserRepository userRepository,
                                    IFcmService fcmService) {
        this.outboxRepository = outboxRepository;
        this.userRepository = userRepository;
        this.fcmService = fcmService;
    }

    @Scheduled(fixedDelay = 15_000L)
    @Transactional
    public void processPending() {
        LocalDateTime now = LocalDateTime.now();
        List<NotificationOutbox> due = outboxRepository.findDuePending(now, MAX_ATTEMPTS);
        for (NotificationOutbox item : due) {
            deliver(item, now);
        }
    }

    private void deliver(NotificationOutbox item, LocalDateTime now) {
        try {
            User user = userRepository.findById(item.getUserId()).orElse(null);
            if (user == null || StringUtils.isBlank(user.getFcmToken())) {
                item.setStatus(NotificationOutbox.STATUS_SENT);
                item.setLastError(null);
                outboxRepository.save(item);
                return;
            }

            Map<String, String> data = new HashMap<>();
            data.put(Constants.FcmDataKey.NOTIFICATION_ID, String.valueOf(item.getId()));
            data.put(Constants.FcmDataKey.RELATED_ID,
                    item.getRelatedId() != null ? item.getRelatedId().toString() : "");
            data.put(Constants.FcmDataKey.TYPE, item.getType());

            fcmService.sendNotificationToOwner(
                    user.getFcmToken(), item.getTitle(), item.getMessage(), data);
            item.setStatus(NotificationOutbox.STATUS_SENT);
            item.setLastError(null);
            outboxRepository.save(item);
        } catch (Exception ex) {
            int nextAttempts = item.getAttempts() + 1;
            item.setAttempts(nextAttempts);
            String err = ex.getMessage();
            item.setLastError(err != null && err.length() > 480 ? err.substring(0, 480) : err);
            if (nextAttempts >= MAX_ATTEMPTS) {
                item.setStatus(NotificationOutbox.STATUS_FAILED);
                log.warn("Outbox {} da het {} lan thu gui FCM", item.getId(), MAX_ATTEMPTS);
            } else {
                long backoffSeconds = 30L * (1L << Math.min(nextAttempts - 1, 4));
                item.setNextRetryAt(now.plusSeconds(backoffSeconds));
            }
            outboxRepository.save(item);
        }
    }
}
