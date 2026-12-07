import 'package:flutter/material.dart';

import '../../data/booking_repository.dart';
import '../../data/models/booking.dart';

/// State tạo đơn đặt sân.
class BookingProvider extends ChangeNotifier {
  BookingProvider({BookingRepository? repository})
      : _repository = repository ?? BookingRepository();

  final BookingRepository _repository;

  bool _isLoading = false;

  bool get isLoading => _isLoading;

  /// Trả về id đơn vừa tạo, hoặc [BookingRepository.failed] (-1) nếu thất bại.
  ///
  /// [idempotencyKey] do màn hình gọi sinh MỘT LẦN cho mỗi lần bấm đặt và giữ
  /// nguyên khi thử lại, để mất mạng giữa chừng không tạo ra đơn trùng.
  Future<int> bookField(Booking booking, {String? idempotencyKey}) async {
    _isLoading = true;
    notifyListeners();

    final bookingId = await _repository.createBooking(
      booking,
      idempotencyKey: idempotencyKey,
    );

    _isLoading = false;
    notifyListeners();

    return bookingId;
  }
}
