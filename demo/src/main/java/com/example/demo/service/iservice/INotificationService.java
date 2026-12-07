package com.example.demo.service.iservice;

import com.example.demo.entity.User;

/**
 * Thông báo cho người dùng thường: lưu DB + bắn FCM.
 */
public interface INotificationService {

    void createAndSendNotification(User user, String title, String message, String type, Long relatedId);
}
