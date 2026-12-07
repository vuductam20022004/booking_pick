package com.example.demo.dto.response;

import com.example.demo.common.PaymentStatus;
import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonProperty;
import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response của {@code GET /api/payment/check-status} trả về cho app.
 *
 * <p>App Flutter chỉ đọc {@code isPaid}; các field còn lại là bổ sung để
 * debug / hiển thị thêm sau này.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@JsonInclude(JsonInclude.Include.NON_NULL)
public class PaymentStatusResponse {

    /**
     * Key app Flutter đang đọc để biết đã trả tiền xong hay chưa.
     *
     * <p>BẮT BUỘC có {@code @JsonProperty("isPaid")}: getter Lombok của field
     * boolean tên {@code paid} là {@code isPaid()}, Jackson sẽ tự suy ra tên
     * JSON là {@code "paid"} — không khớp với {@code data['isPaid']} mà app
     * đang đọc.
     */
    @JsonProperty("isPaid")
    private boolean paid;

    private PaymentStatus status;

    private String orderId;

    private Long amount;

    private String message;

    public static PaymentStatusResponse pending(String orderId, String message) {
        return new PaymentStatusResponse(false, PaymentStatus.PENDING, orderId, null, message);
    }
}
