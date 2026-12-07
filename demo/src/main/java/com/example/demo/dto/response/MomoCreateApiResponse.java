package com.example.demo.dto.response;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response MoMo trả về ở API {@code /v2/gateway/api/create}.
 */
@Getter
@Setter
@NoArgsConstructor
@JsonIgnoreProperties(ignoreUnknown = true)
public class MomoCreateApiResponse {

    private String partnerCode;
    private String orderId;
    private String requestId;
    private Long amount;
    private Long responseTime;
    private String message;

    /** 0 = tạo giao dịch thành công. */
    private Integer resultCode;

    /** Link mở trang thanh toán trên web. */
    private String payUrl;

    /** Deep link mở trực tiếp app MoMo. */
    private String deeplink;

    /** Nội dung để vẽ mã QR cho app MoMo quét. */
    private String qrCodeUrl;

    public boolean isSuccess() {
        return resultCode != null && resultCode == 0;
    }
}
