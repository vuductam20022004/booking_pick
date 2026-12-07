import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'models/booking.dart';
import 'models/booking_services.dart';
import 'models/recurring_booking.dart';

/// Tạo đơn đặt sân và hỏi giá.
class BookingRepository {
  BookingRepository({ApiClient? apiClient})
    : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Giá trị trả về khi tạo đơn thất bại. Giữ đúng quy ước cũ (-1) để
  /// `BookingProvider` và màn hình thanh toán không phải sửa logic.
  static const int failed = -1;

  /// Hỏi giá trước khi đặt — **nguồn sự thật duy nhất về giá**.
  ///
  /// Màn hình chọn giờ vẫn tính giá tại chỗ để hiện ngay khi người dùng bấm ô,
  /// nhưng số tiền THẬT SỰ gửi lên phải lấy từ đây; nếu không, client và server
  /// có hai công thức giá và sớm muộn sẽ lệch nhau.
  Future<BookingQuote> quote({
    required int clubId,
    required String bookingDate,
    required List<Map<String, dynamic>> details,
    List<AddonSelection> services = const [],
  }) async {
    final data = await _api.post(
      ApiEndpoints.bookingQuote,
      body: {
        'clubId': clubId,
        'bookingDate': bookingDate,
        'details': details,
        if (services.isNotEmpty)
          'services': services.map((service) => service.toJson()).toList(),
      },
    );
    if (data is! Map<String, dynamic>) throw ApiException.badFormat(200);
    final serviceLines = data['services'];
    if (services.isNotEmpty &&
        (serviceLines is! List || serviceLines.length != services.length)) {
      throw ApiException.badFormat(200);
    }
    return BookingQuote.fromJson(data);
  }

  Future<BookingReceipt> submitBooking(
    Booking booking, {
    required String idempotencyKey,
  }) async {
    final data = await _postBooking(booking, idempotencyKey);
    if (data is! Map<String, dynamic> ||
        data['id'] is! int ||
        data['totalPrice'] is! int) {
      throw ApiException.badFormat(200);
    }
    return BookingReceipt(
      id: data['id'] as int,
      totalPrice: data['totalPrice'] as int,
    );
  }

  Future<RecurringBookingPreview> quoteRecurring(
    WeeklyBookingRequest request,
  ) async {
    final data = await _api.post(
      ApiEndpoints.recurringBookingQuote,
      body: request.toJson(),
    );
    if (data is! Map<String, dynamic>) throw ApiException.badFormat(200);
    return RecurringBookingPreview.fromJson(data);
  }

  Future<RecurringBookingReceipt> submitRecurring(
    RecurringBookingPreview preview, {
    required String idempotencyKey,
  }) async {
    final data = await _api.post(
      ApiEndpoints.recurringBookings,
      body: preview.request.toJson(quoteCode: preview.quoteCode),
      extraHeaders: {'Idempotency-Key': idempotencyKey},
    );
    if (data is! Map<String, dynamic>) throw ApiException.badFormat(200);
    return RecurringBookingReceipt.fromJson(data);
  }

  Future<List<BookedAddon>> bookedServices(int bookingId) async {
    final data = await _api.get(ApiEndpoints.bookedServices(bookingId)) as List;
    return data.cast<Map<String, dynamic>>().map(BookedAddon.fromJson).toList();
  }

  /// Trả về id đơn vừa tạo, hoặc [failed] nếu thất bại.
  ///
  /// [idempotencyKey]: client sinh một UUID cho MỖI lần bấm đặt. Nếu mất mạng
  /// rồi thử lại với cùng khoá, server trả lại đúng đơn cũ thay vì tạo đơn
  /// thứ hai — khách không bị đặt trùng và không bị tính tiền hai lần.
  Future<int> createBooking(Booking booking, {String? idempotencyKey}) async {
    try {
      final data = await _postBooking(booking, idempotencyKey);

      if (data is Map<String, dynamic> && data['id'] != null) {
        return data['id'] as int;
      }
      debugPrint(
        '[Booking] Server tra 2xx nhung khong co "id" trong body: $data',
      );
      return failed;
    } on ApiException catch (e) {
      // Backend trả envelope {status, code, message} khi lỗi, ví dụ
      // code 1006 = "Đã xảy ra lỗi khi tạo booking".
      debugPrint('[Booking] Tao don that bai: $e');
      return failed;
    }
  }

  Future<dynamic> _postBooking(Booking booking, String? idempotencyKey) =>
      _api.post(
        ApiEndpoints.bookings,
        body: booking.toJson(),
        extraHeaders:
            idempotencyKey == null ? null : {'Idempotency-Key': idempotencyKey},
      );
}
