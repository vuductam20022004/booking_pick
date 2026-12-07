package com.example.demo.service.iservice;

/**
 * Lưu / lấy FCM token của chủ sân.
 */
public interface IChuSanFcmTokenService {

    void saveFcmToken(Long chuSanId, String fcmToken);

    String getTokenByChuSanId(Long chuSanId);
}
