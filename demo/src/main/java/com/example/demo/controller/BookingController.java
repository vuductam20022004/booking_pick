package com.example.demo.controller;

import com.example.demo.dto.request.BookingQuoteRequest;
import com.example.demo.dto.request.BookingRequest;
import com.example.demo.dto.response.BookingDetailResponse;
import com.example.demo.dto.response.BookingQuoteResponse;
import com.example.demo.entity.BookedAddon;
import com.example.demo.entity.Booking;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.IBookingDetailService;
import com.example.demo.service.iservice.IBookingService;
import com.example.demo.service.iservice.IPricingService;
import com.example.demo.service.iservice.IUserService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

/**
 * Toàn bộ endpoint /api/bookings.
 */
@RestController
@RequestMapping("/api/bookings")
public class BookingController {

    private final IBookingService bookingService;
    private final IBookingDetailService bookingDetailService;
    private final IPricingService pricingService;
    private final IUserService userService;

    public BookingController(IBookingService bookingService,
                             IBookingDetailService bookingDetailService,
                             IPricingService pricingService,
                             IUserService userService) {
        this.bookingService = bookingService;
        this.bookingDetailService = bookingDetailService;
        this.pricingService = pricingService;
        this.userService = userService;
    }

    /**
     * POST /api/bookings — tạo đơn đặt sân. YÊU CẦU ĐĂNG NHẬP.
     *
     * <p>Danh tính lấy từ JWT, KHÔNG từ body. Trước đây body có field
     * {@code userId} và endpoint lại permitAll, nên ai cũng đặt được đơn đứng
     * tên người khác — lỗ hổng đó càng nguy hiểm khi gắn thêm AI agent có thể
     * bị dụ bằng câu "đặt giúp tôi cho userId 2".
     *
     * <p>Header {@code Idempotency-Key} (tuỳ chọn, nên gửi): client sinh một
     * UUID cho mỗi lần bấm đặt. Gửi lại cùng khoá sẽ nhận đúng đơn cũ thay vì
     * tạo đơn trùng.
     *
     * <p>Số tiền cũng do server quyết định: {@code totalPrice} trong body bị
     * bỏ qua, giá tính lại bằng cùng {@code IPricingService} mà {@code /quote}
     * dùng. Sân chưa có bảng giá, hoặc khung giờ nằm ngoài mọi khoảng giá đã
     * cấu hình, thì đơn bị TỪ CHỐI (400) chứ không lưu theo giá client.
     */
    @PostMapping
    public ResponseEntity<Booking> createBooking(
            @RequestBody @Valid BookingRequest request,
            @RequestHeader(value = "Idempotency-Key", required = false) String idempotencyKey,
            @AuthenticationPrincipal UserDetails userDetails) {

        Long userId = requireUserId(userDetails);
        return ResponseEntity.ok(bookingService.createBooking(request, userId, idempotencyKey));
    }

    /**
     * POST /api/bookings/quote — hỏi giá trước khi đặt, không tạo đơn.
     *
     * <p>Là nguồn sự thật duy nhất về giá: app và AI agent đều hỏi ở đây thay
     * vì mỗi bên tự tính theo bảng khung giờ riêng.
     */
    @PostMapping("/quote")
    public ResponseEntity<BookingQuoteResponse> quote(
            @RequestBody @Valid BookingQuoteRequest request,
            @AuthenticationPrincipal UserDetails userDetails) {

        requireUserId(userDetails);
        return ResponseEntity.ok(pricingService.quote(
                request.getClubId(), request.getBookingDate(), request.getDetails(), request.getServices()));
    }

    @GetMapping("/{bookingId}/services")
    public List<BookedAddon> getBookingServices(@PathVariable Long bookingId,
                                               @AuthenticationPrincipal UserDetails userDetails) {
        return bookingService.getBookedServices(bookingId, requireUserId(userDetails));
    }

    /** GET /api/bookings/booked-fields?clubId= — các slot đã bị đặt của một sân. */
    @GetMapping("/booked-fields")
    public ResponseEntity<List<Map<String, Object>>> getBookedFields(@RequestParam Long clubId) {
        return ResponseEntity.ok(bookingDetailService.getReservedSlotsByClub(clubId));
    }

    /**
     * GET /api/bookings/booked-user — lịch sử đặt sân của CHÍNH người đang
     * đăng nhập. YÊU CẦU ĐĂNG NHẬP.
     *
     * <p>ĐÃ SỬA: trước đây endpoint này permitAll và nhận userId từ đường
     * dẫn, nên ai cũng đọc được lịch sử của người khác chỉ bằng cách đổi số
     * trong URL. Danh tính giờ lấy từ JWT y như {@link #createBooking}.
     */
    @GetMapping("/booked-user")
    public ResponseEntity<List<BookingDetailResponse>> getMyBookings(
            @AuthenticationPrincipal UserDetails userDetails) {

        return ResponseEntity.ok(bookingDetailService.getBookingByUser(requireUserId(userDetails)));
    }

    // ------------------------------------------------------------- nội bộ

    /** Lấy id người dùng từ JWT; ném 401 nếu chưa đăng nhập. */
    private Long requireUserId(UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return userService.getByEmail(userDetails.getUsername()).getId();
    }
}
