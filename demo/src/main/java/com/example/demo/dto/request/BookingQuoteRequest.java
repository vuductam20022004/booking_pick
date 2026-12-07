package com.example.demo.dto.request;

import com.example.demo.utils.DateUtils;
import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.util.List;

/**
 * Body của POST /api/bookings/quote — hỏi giá trước khi đặt.
 *
 * <p>Giống {@link BookingRequest} nhưng KHÔNG có totalHour/totalPrice:
 * đó chính là thứ server tính ra và trả về.
 */
@Getter
@Setter
@NoArgsConstructor
public class BookingQuoteRequest {

    private Long clubId;

    @JsonFormat(pattern = DateUtils.DATE_PATTERN)
    private LocalDate bookingDate;

    /** Danh sách khung giờ muốn đặt. Trường {@code price} trong này bị bỏ qua. */
    private List<BookingDetailRequest> details;

    @Size(max = 20)
    private List<@NotNull @Valid AddonSelection> services;
}
