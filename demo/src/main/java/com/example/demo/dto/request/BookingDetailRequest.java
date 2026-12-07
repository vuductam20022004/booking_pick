package com.example.demo.dto.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalTime;

/**
 * Một dòng chi tiết (1 sân - 1 khung giờ) trong {@link BookingRequest}.
 */
@Getter
@Setter
@NoArgsConstructor
public class BookingDetailRequest {

    @NotBlank(message = "không được thiếu")
    private String fieldId;

    @NotNull(message = "không được thiếu")
    private LocalTime timeStart;

    @NotNull(message = "không được thiếu")
    private LocalTime timeEnd;

    /**
     * Bỏ qua — giá slot lấy từ bảng giá của sân, giống như
     * {@code BookingQuoteRequest} đã ghi rõ từ trước.
     */
    private int price;
}
