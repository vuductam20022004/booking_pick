enum BookingPaymentStatus { unpaid, pending, paid, failed }

class BookingPayment {
  const BookingPayment({
    required this.bookingId,
    required this.bookingDate,
    required this.amount,
    required this.status,
    required this.momoAvailable,
    this.orderId,
  });

  final int bookingId;
  final String bookingDate;
  final int amount;
  final BookingPaymentStatus status;
  final bool momoAvailable;
  final String? orderId;

  static BookingPayment? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['bookingId'] ?? value['booking_id'];
    final date = value['bookingDate'] ?? value['booking_date'];
    final amount = value['amount'];
    final available = value['momoAvailable'] ?? value['momo_available'];
    final status = switch (value['status']) {
      'UNPAID' => BookingPaymentStatus.unpaid,
      'PENDING' => BookingPaymentStatus.pending,
      'PAID' => BookingPaymentStatus.paid,
      'FAILED' => BookingPaymentStatus.failed,
      _ => null,
    };
    if (id is! int ||
        id <= 0 ||
        date is! String ||
        DateTime.tryParse(date) == null ||
        amount is! int ||
        amount < 0 ||
        available is! bool ||
        status == null) {
      return null;
    }
    return BookingPayment(
      bookingId: id,
      bookingDate: date,
      amount: amount,
      status: status,
      momoAvailable: available,
      orderId: value['orderId'] is String ? value['orderId'] as String : null,
    );
  }
}
