package com.example.demo.dto.response;

import com.example.demo.common.PaymentStatus;
import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Response của {@code POST /api/payment/create-momo} trả về cho app.
 *
 * <p>Tên field CỐ ĐỊNH theo đúng những key mà {@code MomoPaymentDialog} bên
 * Flutter đang đọc: {@code resultCode}, {@code qrCodeUrl}, {@code deeplink},
 * {@code message}. Đổi tên các field này là làm vỡ app.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@JsonInclude(JsonInclude.Include.NON_NULL)
public class PaymentCreateResponse {

    /** 0 = tạo giao dịch thành công; app chỉ hiện QR khi field này bằng 0. */
    private Integer resultCode;

    private String message;

    /** Nội dung để app vẽ mã QR. */
    private String qrCodeUrl;

    /** Deep link mở app MoMo. */
    private String deeplink;

    /** Link trang thanh toán web, để dành khi cần mở bằng trình duyệt. */
    private String payUrl;

    /** Mã đơn đã gửi sang MoMo, dùng để gọi check-status. */
    private String orderId;

    private Long amount;

    private PaymentStatus status;
}
