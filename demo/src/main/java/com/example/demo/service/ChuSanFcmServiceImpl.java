package com.example.demo.service;

import com.example.demo.common.Constants;
import com.example.demo.service.iservice.IChuSanFcmService;
import com.example.demo.utils.StringUtils;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.Notification;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * Gửi push notification tới chủ sân.
 */
@Service
public class ChuSanFcmServiceImpl implements IChuSanFcmService {

    private static final Logger log = LoggerFactory.getLogger(ChuSanFcmServiceImpl.class);

    @Override
    public void sendNotification(String token, String title, String body) {
        if (StringUtils.isBlank(token)) {
            return;
        }

        Message message = Message.builder()
                .setToken(token)
                .setNotification(Notification.builder()
                        .setTitle(title)
                        .setBody(body)
                        .build())
                .putData(Constants.FcmDataKey.CLICK_ACTION, Constants.FLUTTER_CLICK_ACTION)
                .build();

        try {
            FirebaseMessaging.getInstance().send(message);
        } catch (FirebaseMessagingException e) {
            log.error("Loi gui FCM cho chu san", e);
        }
    }
}
