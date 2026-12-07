package com.example.demo.service.iservice;

import com.example.demo.dto.request.MomoIpnRequest;
import com.example.demo.dto.response.BookingPaymentResponse;
import com.example.demo.dto.response.PaymentCreateResponse;
import com.example.demo.dto.response.PaymentStatusResponse;

/**
 * Nghiệp vụ thanh toán MoMo.
 */
public interface IPaymentService {

    /**
     * Tạo giao dịch MoMo cho một đơn đặt sân.
     *
     * <p>ĐÃ SỬA: số tiền KHÔNG còn lấy từ tham số của client mà đọc từ
     * {@code booking.total_price} đã lưu. Trước đây client tự khai amount qua
     * query param và server không hề đối chiếu với đơn, nên trả 1.000đ cho
     * đơn 500.000đ là chuyện bình thường.
     *
     * @param orderId      mã đơn do app sinh, dạng {@code BOOK_<bookingId>_<timestamp>}
     * @param userId       id người gọi, lấy từ JWT — đơn phải thuộc người này
     * @param clientAmount số tiền client gửi lên, CHỈ dùng để ghi log khi lệch;
     *                     có thể null
     */
    PaymentCreateResponse createMomoPayment(String orderId, Long userId, Long clientAmount);

    BookingPaymentResponse bookingPayment(Long bookingId, Long userId);

    /**
     * Tra trạng thái thanh toán của một đơn CỦA CHÍNH người gọi.
     *
     * <p>Ưu tiên trạng thái đã lưu trong DB (do IPN cập nhật). Nếu vẫn đang
     * chờ thì hỏi trực tiếp MoMo — nhờ vậy lúc dev không có IPN public vẫn
     * biết được kết quả.
     *
     * <p>ĐÃ SỬA: trước đây chỉ cần đăng nhập là tra được trạng thái của đơn
     * bất kỳ. Đơn không thuộc người gọi thì trả đúng như đơn không tồn tại
     * (xem impl) — không tiết lộ cả việc giao dịch đó có hay không.
     *
     * @param userId id người gọi, lấy từ JWT
     */
    PaymentStatusResponse checkStatus(String orderId, Long userId);

    /**
     * Xử lý IPN do MoMo gọi server-to-server. Đây là nguồn sự thật về kết quả
     * thanh toán.
     *
     * @return true nếu chữ ký hợp lệ và đã xử lý
     */
    boolean handleIpn(MomoIpnRequest request);
}
