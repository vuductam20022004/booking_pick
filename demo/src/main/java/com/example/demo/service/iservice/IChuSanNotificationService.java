package com.example.demo.service.iservice;

/**
 * Thông báo cho chủ sân: tra token rồi gửi FCM.
 */
public interface IChuSanNotificationService {

    void notifyUser(Long chuSanId, String title, String body);
}
