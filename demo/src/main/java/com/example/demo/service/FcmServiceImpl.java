package com.example.demo.service;

import com.example.demo.service.iservice.IFcmService;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.Notification;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

import java.util.Map;

/**
 * Gửi push notification tới một thiết bị qua FCM (Firebase Admin SDK).
 */
@Service
public class FcmServiceImpl implements IFcmService {

    private static final Logger log = LoggerFactory.getLogger(FcmServiceImpl.class);

    @Override
    public void sendNotificationToOwner(String token, String title, String body, Map<String, String> data) {
        if (token == null || token.isBlank()) {
            log.warn("Bo qua gui FCM: token rong");
            return;
        }

        try {
            Notification notification = Notification.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build();

            Message.Builder messageBuilder = Message.builder()
                    .setToken(token)
                    .setNotification(notification);

            if (data != null) {
                messageBuilder.putAllData(data);
            }

            String response = FirebaseMessaging.getInstance().send(messageBuilder.build());
            log.info("Da gui thong bao FCM thanh cong: {}", response);
        } catch (Exception e) {
            log.error("Loi gui thong bao FCM", e);
        }
    }
}
