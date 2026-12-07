


class BookingDetail {
  final String fieldId;
  final String timeStart;
  final String timeEnd;
  final int price;

  BookingDetail({
    required this.fieldId,
    required this.timeStart,
    required this.timeEnd,
    required this.price,
  });

  Map<String, dynamic> toJson() => {
    'fieldId': fieldId,
    'timeStart': timeStart,
    'timeEnd': timeEnd,
    'price': price,
  };
  @override
  String toString() => toJson().toString();
}