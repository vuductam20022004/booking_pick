package com.example.demo.dto.response;

import lombok.AllArgsConstructor;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Một dòng lịch sử đặt sân của người dùng
 * (GET /api/bookings/booked-user).
 *
 * <p>Thứ tự field phải khớp đúng thứ tự cột trong câu native query
 * {@code BookingDetailRepository#findBookingDetailsByUserId} vì
 * {@code @AllArgsConstructor} sinh constructor theo thứ tự khai báo.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class BookingDetailResponse {

    private String bookingDate;
    private String fieldId;
    private String timeStart;
    private String timeEnd;
    private Long bookingDetailId;

    private String tenSan;
    private String diaChiSan;
    private Long sanId;

    private String tenChuSan;
    private String phoneChuSan;
    private Long chuSanId;

    private String tenNguoiDat;
    private String phoneNguoiDat;
    private Long userId;

    /** Giữ tên camelCase để JSON key vẫn là "trangThaiCheckIn" như code cũ. */
    private Long trangThaiCheckIn;

    /** Đơn của dòng lịch sử này có giao dịch PAID. */
    private boolean canReview;

    private Long bookingId;
}
