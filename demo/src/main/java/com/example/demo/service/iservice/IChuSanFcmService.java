package com.example.demo.service.iservice;

/**
 * Gửi push notification tới chủ sân qua FCM.
 */
public interface IChuSanFcmService {

    void sendNotification(String token, String title, String body);
}
