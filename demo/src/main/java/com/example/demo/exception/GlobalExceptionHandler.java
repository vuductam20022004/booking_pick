package com.example.demo.exception;

import com.example.demo.common.ApiResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.ServletRequestBindingException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.NoHandlerFoundException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.stream.Collectors;

/**
 * Nơi duy nhất xử lý exception bắn ra từ controller.
 * Nhờ vậy controller không cần try/catch nữa.
 */
@RestControllerAdvice
public class GlobalExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<ApiResponse<Void>> handleBusiness(BusinessException ex) {
        ErrorCode errorCode = ex.getErrorCode();
        log.warn("Loi nghiep vu [{}]: {}", errorCode.getCode(), ex.getMessage());
        return ResponseEntity.status(errorCode.getHttpStatus())
                .body(ApiResponse.error(errorCode, ex.getMessage()));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiResponse<Void>> handleValidation(MethodArgumentNotValidException ex) {
        String detail = ex.getBindingResult().getFieldErrors().stream()
                .map(fieldError -> fieldError.getField() + ": " + fieldError.getDefaultMessage())
                .collect(Collectors.joining("; "));
        log.warn("Du lieu khong hop le: {}", detail);
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST, detail));
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<ApiResponse<Void>> handleIllegalArgument(IllegalArgumentException ex) {
        log.warn("Tham so khong hop le: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST, ex.getMessage()));
    }

    // --------------------------------------------------------------------
    // Request sai từ phía client -> 400.
    //
    // ĐÃ SỬA: cả nhóm này trước đây rơi vào handleUnexpected() nên trả 500,
    // tức là lỗi của người gọi bị báo thành lỗi server. Message cũ còn để lọ
    // chi tiết nội bộ ra ngoài, ví dụ "Failed to convert value of type
    // 'java.lang.String' to required type 'java.lang.Long'".
    //
    // Tên tham số thì vẫn trả về vì đó là phần hợp đồng API, client cần biết
    // mình thiếu cái gì; riêng chi tiết nội bộ thì chỉ ghi log.
    // --------------------------------------------------------------------

    /** Thiếu query param bắt buộc, ví dụ {@code /booked-fields} không có clubId. */
    @ExceptionHandler(MissingServletRequestParameterException.class)
    public ResponseEntity<ApiResponse<Void>> handleMissingParam(
            MissingServletRequestParameterException ex) {
        log.warn("Thieu tham so: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST,
                        "Thiếu tham số bắt buộc: " + ex.getParameterName()));
    }

    /** Tham số sai kiểu, ví dụ {@code ?clubId=abc} hay {@code /api/fields/abc/prices}. */
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<ApiResponse<Void>> handleTypeMismatch(
            MethodArgumentTypeMismatchException ex) {
        log.warn("Tham so sai kieu: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST,
                        "Tham số '" + ex.getName() + "' không đúng kiểu dữ liệu."));
    }

    /** Body thiếu hoặc không phải JSON hợp lệ. */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<ApiResponse<Void>> handleNotReadable(HttpMessageNotReadableException ex) {
        log.warn("Body khong doc duoc: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST,
                        "Body request không hợp lệ: phải là JSON đúng định dạng."));
    }

    /**
     * Các lỗi bind còn lại, ví dụ thiếu header bắt buộc.
     *
     * <p>Đứng sau cùng trong nhóm: {@link MissingServletRequestParameterException}
     * là class con của exception này, nhưng Spring luôn chọn handler khớp sát
     * nhất nên ca thiếu query param vẫn vào handler riêng ở trên.
     */
    @ExceptionHandler(ServletRequestBindingException.class)
    public ResponseEntity<ApiResponse<Void>> handleBinding(ServletRequestBindingException ex) {
        log.warn("Loi bind request: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.BAD_REQUEST.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.BAD_REQUEST,
                        "Request thiếu thông tin bắt buộc."));
    }

    /**
     * URL không khớp endpoint nào -> 404.
     *
     * <p>ĐÃ SỬA: Spring Boot 3.2 không ném {@code NoHandlerFoundException} nữa
     * mà để handler tài nguyên tĩnh ném {@link NoResourceFoundException}. Hai
     * exception đó trước đây rơi vào {@link #handleUnexpected} nên MỌI đường
     * dẫn sai đều trả 500 kèm nguyên văn "No static resource ...": client
     * không phân biệt được "gọi sai đường dẫn" với "server sập", và
     * thông báo lộ chi tiết nội bộ ra ngoài.
     *
     * <p>Đường dẫn bị gọi sai chỉ ghi vào log, KHÔNG trả lại cho client để
     * không phản chiếu input của người gọi vào response.
     */
    @ExceptionHandler({NoResourceFoundException.class, NoHandlerFoundException.class})
    public ResponseEntity<ApiResponse<Void>> handleNotFound(Exception ex) {
        log.warn("Khong tim thay duong dan: {}", ex.getMessage());
        return ResponseEntity.status(ErrorCode.NOT_FOUND.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.NOT_FOUND, "Không tìm thấy đường dẫn yêu cầu."));
    }

    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiResponse<Void>> handleUnexpected(Exception ex) {
        log.error("Loi khong mong doi", ex);
        return ResponseEntity.status(ErrorCode.INTERNAL_ERROR.getHttpStatus())
                .body(ApiResponse.error(ErrorCode.INTERNAL_ERROR,
                        "Lỗi hệ thống, vui lòng thử lại sau."));
    }
}
