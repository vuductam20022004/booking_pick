package com.example.demo.dto.response;

import com.example.demo.entity.BookedAddon;
import com.example.demo.utils.DateUtils;
import com.fasterxml.jackson.annotation.JsonFormat;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;

/**
 * Báo giá cho một lượt đặt sân — NGUỒN SỰ THẬT DUY NHẤT về giá.
 *
 * <p>Trước đây giá được tính ở client: màn hình chọn giờ tự map khung giờ
 * ("05:00-12:00", "12:00-18:00", "18:00-23:00" hard-code trong Dart) rồi cộng
 * tay. Khi thêm AI agent thì sẽ có bản tính giá thứ BA, và ba bản chắc chắn sẽ
 * lệch nhau. Endpoint này để mọi phía hỏi cùng một chỗ.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class BookingQuoteResponse {

    private Long clubId;

    @JsonFormat(pattern = DateUtils.DATE_PATTERN)
    private LocalDate bookingDate;

    /** Tổng số giờ, làm tròn như client cũ: round(số slot * 30 / 60). */
    private int totalHour;

    /** Tổng tiền (VND) gồm khung giờ và dịch vụ. */
    private long totalPrice;

    /** Chi tiết giá từng slot, để client hiện bảng kê. */
    private List<QuoteItem> items;

    private long courtTotal;
    private long serviceTotal;
    private List<BookedAddon> services;

    @Getter
    @Setter
    @NoArgsConstructor
    @AllArgsConstructor
    @Builder
    public static class QuoteItem {
        private String fieldId;
        private LocalTime timeStart;
        private LocalTime timeEnd;

        /** Giá của riêng slot này. */
        private long price;

        /** Khung giá đã áp dụng, ví dụ "12:00-18:00" — để client/agent giải thích được. */
        private String appliedRange;
    }
}
