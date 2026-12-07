/// Giá của một khung giờ trên một sân, map từ `GET /api/fields/{id}/prices`.
class PriceRange {
  final String nameField;
  final String timeRange;
  final int price;

  PriceRange({
    required this.nameField,
    required this.timeRange,
    required this.price,
  });

  /// `price` ở backend là `BigDecimal` nên JSON có thể là `150000` hoặc
  /// `150000.00`. Code cũ gán thẳng `json['price']` vào `int` -> ném TypeError
  /// ngay khi cột có phần thập phân. Dùng `num.toInt()` cho chắc.
  factory PriceRange.fromJson(Map<String, dynamic> json) {
    return PriceRange(
      nameField: json['nameField']?.toString() ?? '',
      timeRange: json['timeRange']?.toString() ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'nameField': nameField,
        'timeRange': timeRange,
        'price': price,
      };

  @override
  String toString() => 'PriceRange($nameField, $timeRange, $price)';
}
