package com.example.demo.controller;

import com.example.demo.dto.request.MomoIpnRequest;
import com.example.demo.dto.response.BookingPaymentResponse;
import com.example.demo.dto.response.PaymentCreateResponse;
import com.example.demo.dto.response.PaymentStatusResponse;
import com.example.demo.exception.BusinessException;
import com.example.demo.exception.ErrorCode;
import com.example.demo.service.iservice.IPaymentService;
import com.example.demo.service.iservice.IUserService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.http.CacheControl;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Thanh toán MoMo.
 *
 * <p>Đường dẫn và tên tham số giữ ĐÚNG như app Flutter đang gọi
 * ({@code MomoPaymentDialog} / {@code PaymentRepository}) để không phải sửa
 * phía client:
 * <ul>
 *   <li>{@code POST /api/payment/create-momo?amount=&bookingId=}</li>
 *   <li>{@code GET  /api/payment/check-status?orderId=}</li>
 * </ul>
 *
 * <p>Thêm mới {@code POST /api/payment/momo-ipn} để MoMo gọi server-to-server.
 */
@RestController
@RequestMapping("/api/payment")
public class PaymentController {

    private static final Logger log = LoggerFactory.getLogger(PaymentController.class);

    private final IPaymentService paymentService;
    private final IUserService userService;

    public PaymentController(IPaymentService paymentService, IUserService userService) {
        this.paymentService = paymentService;
        this.userService = userService;
    }

    /**
     * Tạo giao dịch MoMo.
     *
     * <p>{@code bookingId} giữ định dạng cũ {@code BOOK_<bookingId>_<timestamp>}.
     * Mã giao dịch thực tế do Java trả về trong {@code orderId}.
     *
     * <p>ĐÃ SỬA: {@code amount} thành tham số TUỲ CHỌN và BỊ Bỏ QUA — số tiền
     * thu thật lấy từ {@code booking.total_price}. Giữ lại tham số để bản app
     * đang chạy không phải sửa; nên bỏ hẳn ở client sau.
     *
     * <p>Đơn phải thuộc người đang đăng nhập.
     */
    @PostMapping("/create-momo")
    public ResponseEntity<PaymentCreateResponse> createMomoPayment(
            @RequestParam(value = "amount", required = false) Long amount,
            @RequestParam("bookingId") String bookingId,
            @AuthenticationPrincipal UserDetails userDetails) {

        Long userId = requireUserId(userDetails);
        log.info("Tao thanh toan MoMo: bookingId={} userId={} amountClientGui={}",
                bookingId, userId, amount);
        return ResponseEntity.ok(paymentService.createMomoPayment(bookingId, userId, amount));
    }

    @GetMapping("/bookings/{bookingId}")
    public ResponseEntity<BookingPaymentResponse> bookingPayment(
            @PathVariable Long bookingId, @AuthenticationPrincipal UserDetails userDetails) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate())
                .body(paymentService.bookingPayment(bookingId, requireUserId(userDetails)));
    }

    /** Lấy id người dùng từ JWT; ném 401 nếu chưa đăng nhập. */
    private Long requireUserId(UserDetails userDetails) {
        if (userDetails == null) {
            throw new BusinessException(ErrorCode.UNAUTHORIZED);
        }
        return userService.getByEmail(userDetails.getUsername()).getId();
    }

    /**
     * Tra trạng thái thanh toán. App poll endpoint này 3 giây một lần.
     *
     * <p>Luôn trả HTTP 200 (kể cả khi chưa có giao dịch) để vòng poll của app
     * không bị nhiễu bởi lỗi 404.
     *
     * <p>ĐÃ SỬA: chỉ trả trạng thái của đơn thuộc người đang đăng nhập. Đơn
     * của người khác nhận đúng response như đơn không tồn tại, nên hợp đồng
     * "luôn 200" ở trên vẫn giữ nguyên.
     */
    @GetMapping("/check-status")
    public ResponseEntity<PaymentStatusResponse> checkStatus(
            @RequestParam("orderId") String orderId,
            @AuthenticationPrincipal UserDetails userDetails) {

        Long userId = requireUserId(userDetails);
        return ResponseEntity.ok().cacheControl(CacheControl.noStore().cachePrivate())
                .body(paymentService.checkStatus(orderId, userId));
    }

    /**
     * IPN — MoMo gọi vào đây để báo kết quả thanh toán. Đây là nguồn sự thật.
     *
     * <p>Endpoint này PUBLIC (MoMo không có JWT của mình) nên tính xác thực
     * dựa HOÀN TOÀN vào chữ ký HMAC trong body; sai chữ ký thì bỏ qua dữ liệu.
     *
     * <p>Theo đặc tả MoMo, phải trả HTTP 204 No Content khi đã nhận. Trả lỗi
     * sẽ làm MoMo gửi lại nhiều lần.
     */
    @PostMapping("/momo-ipn")
    public ResponseEntity<Void> handleMomoIpn(@RequestBody MomoIpnRequest request) {
        log.info("Nhan IPN tu MoMo: orderId={} resultCode={}",
                request.getOrderId(), request.getResultCode());

        boolean handled = paymentService.handleIpn(request);
        if (!handled) {
            log.warn("IPN khong xu ly duoc cho orderId={}", request.getOrderId());
        }

        return ResponseEntity.noContent().build();
    }
}
