package com.example.demo.common;

import com.example.demo.exception.ErrorCode;
import com.fasterxml.jackson.annotation.JsonInclude;

/**
 * Envelope chuẩn cho response của API.
 *
 * <p>Cố tình là SUPERSET của mọi shape response cũ để client hiện tại không vỡ:
 * <ul>
 *   <li>{@code status} + {@code message} - giống DTO {@code ResponseMessage} cũ
 *       (dùng ở /api/chu-san/*);</li>
 *   <li>{@code success} - giống body cũ của /api/user/register
 *       ({@code {"success": false, "message": ...}});</li>
 *   <li>{@code code} + {@code data} - field thêm mới, client cũ bỏ qua được.</li>
 * </ul>
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public class ApiResponse<T> {

    private String status;
    private Boolean success;
    private String code;
    private String message;
    private T data;

    public ApiResponse() {
    }

    public ApiResponse(String status, String code, String message, T data) {
        this.status = status;
        this.success = Constants.STATUS_SUCCESS.equals(status);
        this.code = code;
        this.message = message;
        this.data = data;
    }

    public static <T> ApiResponse<T> success(T data) {
        return new ApiResponse<>(Constants.STATUS_SUCCESS, null, null, data);
    }

    public static <T> ApiResponse<T> success(String message, T data) {
        return new ApiResponse<>(Constants.STATUS_SUCCESS, null, message, data);
    }

    public static ApiResponse<Void> success(String message) {
        return new ApiResponse<>(Constants.STATUS_SUCCESS, null, message, null);
    }

    public static ApiResponse<Void> error(ErrorCode errorCode) {
        return new ApiResponse<>(Constants.STATUS_ERROR, errorCode.getCode(), errorCode.getMessage(), null);
    }

    public static ApiResponse<Void> error(ErrorCode errorCode, String message) {
        return new ApiResponse<>(Constants.STATUS_ERROR, errorCode.getCode(), message, null);
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String status) {
        this.status = status;
    }

    public Boolean getSuccess() {
        return success;
    }

    public void setSuccess(Boolean success) {
        this.success = success;
    }

    public String getCode() {
        return code;
    }

    public void setCode(String code) {
        this.code = code;
    }

    public String getMessage() {
        return message;
    }

    public void setMessage(String message) {
        this.message = message;
    }

    public T getData() {
        return data;
    }

    public void setData(T data) {
        this.data = data;
    }
}
