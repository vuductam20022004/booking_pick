package com.example.demo.dto.request;

import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body của POST /api/fcm/save-token.
 *
 * <p>Tên class đổi từ {@code ChuSanFCMTokenRequest}; tên field giữ nguyên
 * nên JSON key client đang gửi (chuSanId, chuSanFCMToken) không đổi.
 */
@Getter
@Setter
@NoArgsConstructor
public class ChuSanFcmTokenRequest {

    private Long chuSanId;
    private String chuSanFCMToken;
}
