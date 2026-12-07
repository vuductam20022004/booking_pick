package com.example.demo.exception;

import org.springframework.http.HttpStatus;

/**
 * Danh mục mã lỗi nghiệp vụ. Mỗi mã gắn sẵn HTTP status tương ứng
 * để {@link GlobalExceptionHandler} không phải tự suy luận.
 */
public enum ErrorCode {

    // --- Lỗi chung ---
    BAD_REQUEST("400", "Dữ liệu không hợp lệ", HttpStatus.BAD_REQUEST),
    UNAUTHORIZED("401", "Chưa xác thực hoặc token không hợp lệ", HttpStatus.UNAUTHORIZED),
    FORBIDDEN("403", "Không có quyền truy cập", HttpStatus.FORBIDDEN),
    NOT_FOUND("404", "Không tìm thấy dữ liệu", HttpStatus.NOT_FOUND),
    INTERNAL_ERROR("500", "Lỗi hệ thống", HttpStatus.INTERNAL_SERVER_ERROR),
    CONFLICT("409", "Thao tác xung đột với trạng thái hiện tại", HttpStatus.CONFLICT),

    // --- Người dùng / chủ sân ---
    EMAIL_EXISTED("1001", "Email đã được sử dụng!", HttpStatus.BAD_REQUEST),
    PHONE_EXISTED("1002", "Số điện thoại đã được đăng ký", HttpStatus.BAD_REQUEST),
    INVALID_CREDENTIALS("1003", "Sai email hoặc mật khẩu", HttpStatus.UNAUTHORIZED),
    USER_NOT_FOUND("1004", "Không tìm thấy người dùng", HttpStatus.NOT_FOUND),
    CHU_SAN_NOT_FOUND("1005", "Chủ sân không tồn tại", HttpStatus.NOT_FOUND),

    // --- Booking ---
    BOOKING_CREATE_FAILED("1006", "Đã xảy ra lỗi khi tạo booking", HttpStatus.BAD_REQUEST),
    PRICE_NOT_CONFIGURED("1013", "Sân chưa cấu hình bảng giá cho khung giờ này",
            HttpStatus.BAD_REQUEST),
    BOOKING_SERVICE_UNAVAILABLE("1014", "Có dịch vụ đã ngừng bán hoặc không thuộc sân này",
            HttpStatus.CONFLICT),
    BOOKING_PRICE_CHANGED("1015", "Giá đã thay đổi. Vui lòng kiểm tra báo giá mới",
            HttpStatus.CONFLICT),
    BOOKING_SLOT_TAKEN("1016", "Khung giờ đã có người đặt", HttpStatus.CONFLICT),

    // --- FCM ---
    FCM_TOKEN_REQUIRED("1007", "Token không được để trống!", HttpStatus.BAD_REQUEST),
    FCM_MISSING_PARAM("1008", "Missing chuSanId or fcmToken", HttpStatus.BAD_REQUEST),

    // --- Thanh toán MoMo ---
    PAYMENT_DISABLED("1009", "Chức năng thanh toán MoMo chưa được cấu hình",
            HttpStatus.SERVICE_UNAVAILABLE),
    PAYMENT_INVALID_AMOUNT("1010", "Số tiền thanh toán không hợp lệ", HttpStatus.BAD_REQUEST),
    PAYMENT_GATEWAY_UNAVAILABLE("1011", "Không kết nối được cổng thanh toán MoMo",
            HttpStatus.BAD_GATEWAY),
    PAYMENT_NOT_FOUND("1012", "Không tìm thấy giao dịch thanh toán", HttpStatus.NOT_FOUND);

    private final String code;
    private final String message;
    private final HttpStatus httpStatus;

    ErrorCode(String code, String message, HttpStatus httpStatus) {
        this.code = code;
        this.message = message;
        this.httpStatus = httpStatus;
    }

    public String getCode() {
        return code;
    }

    public String getMessage() {
        return message;
    }

    public HttpStatus getHttpStatus() {
        return httpStatus;
    }
}
