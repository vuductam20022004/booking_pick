package com.example.demo.service;

import com.example.demo.service.iservice.IChuSanFcmService;
import com.example.demo.service.iservice.IChuSanFcmTokenService;
import com.example.demo.service.iservice.IChuSanNotificationService;
import org.springframework.stereotype.Service;

@Service
public class ChuSanNotificationServiceImpl implements IChuSanNotificationService {

    private final IChuSanFcmTokenService chuSanFcmTokenService;
    private final IChuSanFcmService chuSanFcmService;

    public ChuSanNotificationServiceImpl(IChuSanFcmTokenService chuSanFcmTokenService,
                                         IChuSanFcmService chuSanFcmService) {
        this.chuSanFcmTokenService = chuSanFcmTokenService;
        this.chuSanFcmService = chuSanFcmService;
    }

    @Override
    public void notifyUser(Long chuSanId, String title, String body) {
        String token = chuSanFcmTokenService.getTokenByChuSanId(chuSanId);
        if (token != null) {
            chuSanFcmService.sendNotification(token, title, body);
        }
    }
}
