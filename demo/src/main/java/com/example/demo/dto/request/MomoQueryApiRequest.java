package com.example.demo.dto.request;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Body gửi SANG MoMo ở API {@code /v2/gateway/api/query} (tra trạng thái).
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MomoQueryApiRequest {

    private String partnerCode;
    private String requestId;
    private String orderId;
    private String lang;
    private String signature;
}
