class WeeklyBookingRequest {
  const WeeklyBookingRequest({
    required this.clubId,
    required this.fieldName,
    required this.firstDate,
    required this.untilDate,
    required this.timeStart,
    required this.durationMinutes,
  });

  final int clubId, durationMinutes;
  final String fieldName, firstDate, untilDate, timeStart;

  WeeklyBookingRequest withEndDate(String endDate) => WeeklyBookingRequest(
    clubId: clubId,
    fieldName: fieldName,
    firstDate: firstDate,
    untilDate: endDate,
    timeStart: timeStart,
    durationMinutes: durationMinutes,
  );

  Map<String, dynamic> toJson({String? quoteCode}) => {
    'clubId': clubId,
    'fieldName': fieldName,
    'firstDate': firstDate,
    'untilDate': untilDate,
    'timeStart': timeStart,
    'durationMinutes': durationMinutes,
    if (quoteCode != null) 'expectedQuote': quoteCode,
  };
}

class RecurringBookingPreview {
  const RecurringBookingPreview({
    required this.request,
    required this.timeEnd,
    required this.totalPrice,
    required this.quoteCode,
    required this.occurrences,
    required this.conflicts,
  });

  final WeeklyBookingRequest request;
  final String timeEnd, quoteCode;
  final int totalPrice;
  final List<PricedBookingDay> occurrences;
  final Set<String> conflicts;

  bool get canBook => conflicts.isEmpty && occurrences.length >= 2;

  factory RecurringBookingPreview.fromJson(Map<String, dynamic> json) {
    return RecurringBookingPreview(
      request: WeeklyBookingRequest(
        clubId: json['clubId'] as int,
        fieldName: json['fieldName'] as String,
        firstDate: json['firstDate'] as String,
        untilDate: json['untilDate'] as String,
        timeStart: json['timeStart'] as String,
        durationMinutes: json['durationMinutes'] as int,
      ),
      timeEnd: json['timeEnd'] as String,
      totalPrice: json['totalPrice'] as int,
      quoteCode: json['quoteCode'] as String,
      occurrences:
          (json['occurrences'] as List)
              .cast<Map<String, dynamic>>()
              .map(
                (day) => PricedBookingDay(
                  day['date'] as String,
                  day['totalPrice'] as int,
                ),
              )
              .toList(),
      conflicts: (json['conflicts'] as List).cast<String>().toSet(),
    );
  }
}

class PricedBookingDay {
  const PricedBookingDay(this.date, this.totalPrice);

  final String date;
  final int totalPrice;
}

class RecurringBookingReceipt {
  const RecurringBookingReceipt(this.id, this.bookingIds);

  final String id;
  final List<int> bookingIds;

  factory RecurringBookingReceipt.fromJson(Map<String, dynamic> json) {
    final ids =
        (json['bookings'] as List)
            .cast<Map<String, dynamic>>()
            .map((booking) => booking['bookingId'] as int)
            .toList();
    if (ids.length < 2 || ids.any((id) => id <= 0)) {
      throw const FormatException('Chuỗi đặt sân thiếu mã đơn');
    }
    return RecurringBookingReceipt(json['id'] as String, ids);
  }
}
