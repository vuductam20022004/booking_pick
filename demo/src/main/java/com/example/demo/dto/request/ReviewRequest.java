package com.example.demo.dto.request;

import com.fasterxml.jackson.annotation.JsonSetter;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;

/**
 * Body của POST /api/reviews.
 *
 * <p>ĐÃ BỎ field {@code user_id}: trước đây client tự khai mình là ai, mà
 * endpoint lại permitAll — nghĩa là bất kỳ ai cũng đặt được đánh giá đứng tên
 * người khác, không giới hạn số lần. Cùng loại lỗi với {@code userId} đã bỏ
 * khỏi {@link BookingRequest}. Nay server lấy danh tính từ JWT.
 *
 * <p>Bản app đang cài vẫn gửi {@code user_id} lên; Jackson bỏ qua field lạ
 * (Spring Boot mặc định {@code FAIL_ON_UNKNOWN_PROPERTIES=false}) nên không
 * cần deploy đồng bộ hai bên.
 */
@Getter
@Setter
@NoArgsConstructor
public class ReviewRequest {

    @NotNull(message = "không được thiếu")
    @Positive(message = "phải lớn hơn 0")
    private Long san_id;

    /**
     * Số sao 1–5.
     *
     * <p>Trước đây là {@code int} không ràng buộc, nên 0, 100 hay -5 đều lưu
     * được và làm lệch điểm trung bình. Để kiểu {@code Integer} để
     * {@code @NotNull} bắt được trường hợp client không gửi gì — nếu để
     * {@code int} thì thiếu field sẽ thành 0 một cách âm thầm.
     */
    @NotNull(message = "không được thiếu")
    @Min(value = 1, message = "phải từ 1 đến 5")
    @Max(value = 5, message = "phải từ 1 đến 5")
    private Integer soSao;

    private String binhLuan;

    // Jackson có thể cắt phần lẻ khi chuyển JSON number thẳng sang Integer.
    @JsonSetter("soSao")
    public void setSoSao(BigDecimal soSao) {
        this.soSao = soSao == null ? null : soSao.intValueExact();
    }
}
