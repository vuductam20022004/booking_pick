package com.example.demo.common;

/**
 * Hằng số dùng chung cho toàn bộ ứng dụng.
 * Không đặt logic ở đây, chỉ khai báo giá trị cố định.
 */
public final class Constants {

    private Constants() {
        // Ngăn khởi tạo
    }

    /** Prefix chung của toàn bộ REST API. */
    public static final String API_PREFIX = "/api";

    /** JWT. */
    public static final String AUTH_HEADER = "Authorization";
    public static final String BEARER_PREFIX = "Bearer ";
    public static final int BEARER_PREFIX_LENGTH = 7;

    /** Trạng thái trả về trong {@link ApiResponse}. */
    public static final String STATUS_SUCCESS = "success";
    public static final String STATUS_ERROR = "error";

    /** Loại thông báo (cột type của bảng notifications). */
    public static final class NotificationType {
        private NotificationType() {
        }

        public static final String BOOKING_CUSTOMER = "BOOKING_CUSTOMER";
        public static final String BOOKING_OWNER = "BOOKING_OWNER";
        public static final String PAYMENT_SUCCESS = "PAYMENT_SUCCESS";
        public static final String SYSTEM = "SYSTEM";
    }

    /** Key trong payload data của FCM - app mobile đọc để điều hướng. */
    public static final class FcmDataKey {
        private FcmDataKey() {
        }

        public static final String NOTIFICATION_ID = "notification_id";
        public static final String RELATED_ID = "related_id";
        public static final String TYPE = "type";
        public static final String CLICK_ACTION = "click_action";
    }

    /** Giá trị click_action mà Flutter yêu cầu để mở app từ notification. */
    public static final String FLUTTER_CLICK_ACTION = "FLUTTER_NOTIFICATION_CLICK";
}
