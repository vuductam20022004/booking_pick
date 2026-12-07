import 'booking_detail.dart';
import 'booking_services.dart';

/// Đơn đặt sân gửi lên `POST /api/bookings`.
///
/// ĐÃ BỎ `userId`: backend lấy danh tính từ JWT, client không khai nữa.
/// Trước đây client tự gửi userId còn endpoint thì permitAll — nghĩa là ai
/// cũng đặt được đơn đứng tên người khác.
class Booking {
  final int clubId;
  final String bookingDate;
  final int totalHour;
  final int totalPrice;
  final String paymentMethod;
  final List<BookingDetail> details;
  final List<AddonSelection> services;
  final int? expectedTotalPrice;

  Booking({
    required this.clubId,
    required this.bookingDate,
    required this.totalHour,
    required this.totalPrice,
    required this.paymentMethod,
    required this.details,
    this.services = const [],
    this.expectedTotalPrice,
  });

  Map<String, dynamic> toJson() => {
        'clubId': clubId,
        'bookingDate': bookingDate,
        'totalHour': totalHour,
        'totalPrice': totalPrice,
        'paymentMethod': paymentMethod,
        'details': details.map((e) => e.toJson()).toList(),
        if (services.isNotEmpty)
          'services': services.map((service) => service.toJson()).toList(),
        if (expectedTotalPrice != null)
          'expectedTotalPrice': expectedTotalPrice,
      };

  @override
  String toString() => toJson().toString();
}
