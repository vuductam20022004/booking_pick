package com.example.demo.config;

import lombok.Getter;
import lombok.Setter;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

/**
 * Cấu hình cổng thanh toán MoMo, đọc từ nhóm property {@code momo.*}.
 *
 * <p>Không hard-code key trong source: lên môi trường thật thì truyền qua biến
 * môi trường ({@code MOMO_SECRET_KEY}...) chứ đừng commit secret vào git.
 */
@Component
@ConfigurationProperties(prefix = "momo")
@Getter
@Setter
public class MomoProperties {

    /** Tắt cờ này thì API thanh toán trả lỗi rõ ràng thay vì gọi MoMo với key sai. */
    private boolean enabled = true;

    private String partnerCode;
    private String partnerName;
    private String storeId;
    private String accessKey;
    private String secretKey;

    /** Base URL của MoMo gateway (sandbox hoặc production). */
    private String endpoint;

    /** Deep link / URL MoMo điều hướng người dùng về sau khi trả tiền. */
    private String redirectUrl;

    /**
     * URL MoMo gọi server-to-server để báo kết quả (IPN).
     *
     * <p>QUAN TRỌNG: phải là địa chỉ PUBLIC. MoMo không gọi được
     * {@code localhost} / {@code 10.0.2.2}. Khi dev hãy mở tunnel
     * (ngrok, cloudflared) rồi điền URL đó vào đây.
     */
    private String ipnUrl;

    /** captureWallet = mở app MoMo / quét QR. */
    private String requestType = "captureWallet";

    private String lang = "vi";

    /** Giới hạn số tiền một giao dịch theo quy định của MoMo (VND). */
    private long minAmount = 1_000L;
    private long maxAmount = 50_000_000L;
}
