package com.example.demo.dto.response;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response MoMo trả về ở API {@code /v2/gateway/api/query}.
 *
 * <p>Ý nghĩa {@code resultCode} (theo tài liệu MoMo):
 * <ul>
 *   <li>0 — đã thanh toán thành công;</li>
 *   <li>1000 — giao dịch đã khởi tạo, đang chờ người dùng xác nhận;</li>
 *   <li>1001/1005/1006/1007... — thất bại hoặc hết hạn;</li>
 *   <li>các mã khác — xem bảng mã lỗi của MoMo.</li>
 * </ul>
 */
@Getter
@Setter
@NoArgsConstructor
@JsonIgnoreProperties(ignoreUnknown = true)
public class MomoQueryApiResponse {

    private String partnerCode;
    private String orderId;
    private String requestId;
    private String extraData;
    private Long amount;
    private Long transId;
    private Integer resultCode;
    private String message;
    private String payType;
    private Long responseTime;

    /** Mã 1000 = đã tạo nhưng người dùng chưa trả tiền. */
    public static final int RESULT_PENDING = 1000;

    public boolean isPaid() {
        return resultCode != null && resultCode == 0;
    }

    public boolean isPending() {
        return resultCode != null && resultCode == RESULT_PENDING;
    }
}
