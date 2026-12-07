package com.example.demo.service.iservice;

import java.util.Map;

/**
 * Gửi push notification qua Firebase Cloud Messaging.
 */
public interface IFcmService {

    void sendNotificationToOwner(String token, String title, String body, Map<String, String> data);
}
