package com.example.demo.common;

/**
 * Trạng thái một giao dịch thanh toán.
 */
public enum PaymentStatus {

    /** Đã tạo giao dịch, đang chờ người dùng trả tiền. */
    PENDING,

    /** MoMo xác nhận đã nhận tiền (resultCode = 0). */
    PAID,

    /** MoMo trả về lỗi dứt điểm (hết hạn, người dùng huỷ, sai thông tin...). */
    FAILED;

    public boolean isFinal() {
        return this != PENDING;
    }
}
