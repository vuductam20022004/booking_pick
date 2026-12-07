package com.example.demo.dto.request;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body MoMo gửi TỚI server mình (IPN - Instant Payment Notification).
 *
 * <p>{@code @JsonIgnoreProperties(ignoreUnknown = true)}: MoMo có thể bổ sung
 * field mới bất cứ lúc nào, không được để việc đó làm vỡ webhook.
 */
@Getter
@Setter
@NoArgsConstructor
@JsonIgnoreProperties(ignoreUnknown = true)
public class MomoIpnRequest {

    private String partnerCode;
    private String orderId;
    private String requestId;
    private Long amount;
    private String orderInfo;
    private String orderType;
    private Long transId;
    private Integer resultCode;
    private String message;
    private String payType;
    private Long responseTime;
    private String extraData;
    private String signature;
}
