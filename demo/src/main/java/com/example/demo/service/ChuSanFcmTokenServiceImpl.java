package com.example.demo.service;

import com.example.demo.entity.ChuSanFcmToken;
import com.example.demo.repository.ChuSanFcmTokenRepository;
import com.example.demo.service.iservice.IChuSanFcmTokenService;
import jakarta.transaction.Transactional;
import org.springframework.stereotype.Service;

import java.time.LocalDateTime;
import java.util.Optional;

@Service
public class ChuSanFcmTokenServiceImpl implements IChuSanFcmTokenService {

    private final ChuSanFcmTokenRepository chuSanFcmTokenRepository;

    public ChuSanFcmTokenServiceImpl(ChuSanFcmTokenRepository chuSanFcmTokenRepository) {
        this.chuSanFcmTokenRepository = chuSanFcmTokenRepository;
    }

    @Override
    @Transactional
    public void saveFcmToken(Long chuSanId, String fcmToken) {
        Optional<ChuSanFcmToken> existing = chuSanFcmTokenRepository.findByChuSanId(chuSanId);

        ChuSanFcmToken token = existing.orElseGet(ChuSanFcmToken::new);
        token.setChuSanId(chuSanId);
        token.setFcmToken(fcmToken);
        token.setCreatedAt(LocalDateTime.now());

        chuSanFcmTokenRepository.save(token);
    }

    @Override
    public String getTokenByChuSanId(Long chuSanId) {
        return chuSanFcmTokenRepository.findByChuSanId(chuSanId)
                .map(ChuSanFcmToken::getFcmToken)
                .orElse(null);
    }
}
