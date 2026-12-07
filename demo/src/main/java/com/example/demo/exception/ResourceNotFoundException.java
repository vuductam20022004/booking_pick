package com.example.demo.exception;

/**
 * Không tìm thấy bản ghi theo id / điều kiện đã cho.
 */
public class ResourceNotFoundException extends BusinessException {

    public ResourceNotFoundException(ErrorCode errorCode) {
        super(errorCode);
    }

    public ResourceNotFoundException(ErrorCode errorCode, String message) {
        super(errorCode, message);
    }

    public ResourceNotFoundException(String resourceName, Object id) {
        super(ErrorCode.NOT_FOUND, "Không tìm thấy " + resourceName + " với id: " + id);
    }
}
