package com.example.demo.exception;

/**
 * Lỗi nghiệp vụ có thể dự đoán được (email trùng, sai mật khẩu, ...).
 * Service ném ra, {@link GlobalExceptionHandler} bắt và dịch thành HTTP response.
 */
public class BusinessException extends RuntimeException {

    private final ErrorCode errorCode;

    public BusinessException(ErrorCode errorCode) {
        super(errorCode.getMessage());
        this.errorCode = errorCode;
    }

    public BusinessException(ErrorCode errorCode, String message) {
        super(message);
        this.errorCode = errorCode;
    }

    public BusinessException(ErrorCode errorCode, String message, Throwable cause) {
        super(message, cause);
        this.errorCode = errorCode;
    }

    public ErrorCode getErrorCode() {
        return errorCode;
    }
}
