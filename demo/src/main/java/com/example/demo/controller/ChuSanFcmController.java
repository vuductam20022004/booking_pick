package com.example.demo.controller;

import com.example.demo.common.ApiResponse;
import com.example.demo.dto.request.ChuSanFcmTokenRequest;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.security.OwnerPrincipal;
import com.example.demo.service.iservice.IChuSanFcmTokenService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Lưu FCM token của chủ sân. Đổi tên từ {@code ChuSanFCMController}.
 */
@RestController
@RequestMapping("/api/fcm")
public class ChuSanFcmController {

    private static final Logger log = LoggerFactory.getLogger(ChuSanFcmController.class);

    private final IChuSanFcmTokenService chuSanFcmTokenService;

    public ChuSanFcmController(IChuSanFcmTokenService chuSanFcmTokenService) {
        this.chuSanFcmTokenService = chuSanFcmTokenService;
    }

    /** POST /api/fcm/save-token */
    @PostMapping("/save-token")
    public ResponseEntity<ApiResponse<Void>> saveToken(@RequestBody ChuSanFcmTokenRequest request,
                                                       @AuthenticationPrincipal OwnerPrincipal owner) {
        if (owner == null || owner.id() == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        if (request == null || request.getChuSanFCMToken() == null || request.getChuSanFCMToken().isBlank()) {
            throw new BusinessException(ErrorCode.FCM_MISSING_PARAM);
        }
        if (request.getChuSanId() != null && !owner.id().equals(request.getChuSanId())) {
            throw new BusinessException(ErrorCode.FORBIDDEN,
                    "Bạn không có quyền cập nhật FCM token của chủ sân khác.");
        }

        log.info("Save FCM token cho chuSanId={}", owner.id());
        chuSanFcmTokenService.saveFcmToken(owner.id(), request.getChuSanFCMToken());
        return ResponseEntity.ok(ApiResponse.success("FCM token saved"));
    }
}
