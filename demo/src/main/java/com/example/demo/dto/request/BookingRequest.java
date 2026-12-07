package com.example.demo.dto.request;

import com.example.demo.utils.DateUtils;
import com.fasterxml.jackson.annotation.JsonFormat;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.util.List;

/**
 * Body của POST /api/bookings.
 *
 * <p>ĐÃ BỎ field {@code userId}: trước đây client tự khai mình là ai, mà
 * endpoint lại permitAll — nghĩa là bất kỳ ai cũng tạo được đơn đứng tên
 * người khác. Nay server lấy danh tính từ JWT, client không khai nữa.
 * Xem {@code BookingController#createBooking}.
 *
 * <p>ĐÃ SỬA: thêm ràng buộc validation. Trước đây body rỗng lọt
 * qua {@code @Valid} rồi chỉ vỡ ở tầng DB, nên response trả về nguyên câu
 * INSERT kèm tên database / bảng / cột. Giờ chặn ngay tại validation và
 * chỉ trả tên field thiếu.
 *
 * <p>{@code totalHour} / {@code totalPrice} / {@code details[].price} KHÔNG
 * CÒN ĐƢỢC DÙNG: server tự tính lại qua {@code IPricingService} rồi mới ghi
 * đơn. Trước đây copy thẳng số tiền client gửi, nên sửa một con số trong
 * JSON là đặt được sân giá 0đ. Giữ lại field để bản app đang chạy không
 * phải sửa — còn gửi lên thì cũng bỏ qua.
 *
 * <p>Cũng vì vậy chúng không cần ràng buộc validation: giá trị có sai thế
 * nào cũng không ảnh hưởng đến đơn được lưu.
 */
@Getter
@Setter
@NoArgsConstructor
public class BookingRequest {

    @NotNull(message = "không được thiếu")
    private Long clubId;

    @NotNull(message = "không được thiếu")
    @JsonFormat(pattern = DateUtils.DATE_PATTERN)
    private LocalDate bookingDate;

    /** Bỏ qua — server tính lại từ bảng giá. Xem javadoc của class. */
    private int totalHour;

    /** Bỏ qua — server tính lại từ bảng giá. Xem javadoc của class. */
    private int totalPrice;

    private String paymentMethod;

    /** {@code @Valid} để validation đi xuống từng dòng chi tiết bên trong. */
    @NotEmpty(message = "phải có ít nhất một khung giờ")
    @Valid
    private List<BookingDetailRequest> details;

    @Size(max = 20)
    private List<@NotNull @Valid AddonSelection> services;

    @PositiveOrZero
    private Long expectedTotalPrice;
}
