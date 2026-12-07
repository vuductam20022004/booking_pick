package com.example.demo.repository;

import com.example.demo.entity.ChuSanFcmToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface ChuSanFcmTokenRepository extends JpaRepository<ChuSanFcmToken, Long> {

    Optional<ChuSanFcmToken> findByChuSanId(Long chuSanId);

    void deleteByChuSanId(Long chuSanId);
}
