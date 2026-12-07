package com.example.demo.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;

/**
 * FCM token của chủ sân (bảng ChuSanFcmToken).
 *
 * <p>Đổi tên class {@code ChuSanFCMToken} -> {@code ChuSanFcmToken} và các field
 * về camelCase chuẩn; tên bảng/cột khai báo tường minh nên dữ liệu không đổi.
 */
@Entity
@Table(name = "ChuSanFcmToken")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class ChuSanFcmToken {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "Id")
    private Long id;

    @Column(name = "ChuSanId", nullable = false)
    private Long chuSanId;

    @Column(name = "FcmToken", nullable = false, length = 512)
    private String fcmToken;

    @Column(name = "CreatedAt", nullable = false)
    private LocalDateTime createdAt = LocalDateTime.now();
}
