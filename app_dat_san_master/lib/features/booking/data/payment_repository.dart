import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'models/booking_payment.dart';

/// Thanh toán MoMo.
///
/// Backend đã có `PaymentController` phục vụ 2 endpoint dưới đây. Luồng:
///   1. app gọi [createMomoPayment] -> nhận `qrCodeUrl` / `deeplink`;
///   2. người dùng quét QR hoặc mở app MoMo trả tiền;
///   3. MoMo gọi IPN về backend (`POST /api/payment/momo-ipn`) để chốt kết quả;
///   4. app poll [checkPaymentStatus] 3 giây/lần cho tới khi `isPaid = true`.
///
/// Nếu backend chưa có URL IPN public (lúc dev), bước 3 không xảy ra nhưng
/// bước 4 vẫn đúng: backend tự hỏi trực tiếp MoMo khi trạng thái còn PENDING.
///
/// Hai endpoint này YÊU CẦU ĐĂNG NHẬP — [ApiClient] tự gắn Bearer token.
class PaymentRepository {
  PaymentRepository({ApiClient? apiClient})
    : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Tạo giao dịch MoMo, trả về `{resultCode, deeplink, qrCodeUrl, ...}`.
  ///
  Future<Map<String, dynamic>> createMomoPayment({
    required int bookingId,
  }) async {
    final data = await _api.post(
      '${ApiEndpoints.createMomoPayment}?bookingId=BOOK_${bookingId}_0',
    );
    return (data as Map).cast<String, dynamic>();
  }

  /// Tra trạng thái giao dịch theo id đơn, trả về `{isPaid, ...}`.
  Future<Map<String, dynamic>> checkPaymentStatus(String orderId) async {
    final data = await _api.get(
      ApiEndpoints.checkPaymentStatus,
      query: {'orderId': orderId},
    );
    return (data as Map).cast<String, dynamic>();
  }

  Future<BookingPayment> bookingPayment(
    int bookingId, {
    bool refresh = false,
  }) async {
    final endpoint = ApiEndpoints.bookingPayment(bookingId);
    final data = await _api.get(endpoint);
    final payment = BookingPayment.tryParse(data);
    if (payment == null || payment.bookingId != bookingId) {
      throw const ApiException(
        statusCode: 502,
        message: 'Không đọc được trạng thái thanh toán.',
      );
    }
    final orderId = payment.orderId;
    if (!refresh ||
        payment.status != BookingPaymentStatus.pending ||
        orderId == null) {
      return payment;
    }
    final status = await checkPaymentStatus(orderId);
    if (status['status'] == 'PENDING') return payment;
    final updated = BookingPayment.tryParse(await _api.get(endpoint));
    if (updated == null || updated.bookingId != bookingId) {
      throw const ApiException(
        statusCode: 502,
        message: 'Không đọc được trạng thái thanh toán.',
      );
    }
    return updated;
  }
}
