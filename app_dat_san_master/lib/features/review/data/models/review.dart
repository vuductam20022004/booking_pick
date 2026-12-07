/// Một đánh giá sân, map từ `GET /api/reviews/{sanId}`.
class Review {
  final int? id;
  final String? fullName;
  final String comment;
  final double rating;
  final String? avtUser;

  Review({
    required this.id,
    required this.fullName,
    required this.comment,
    required this.rating,
    required this.avtUser,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id: (json['id'] as num?)?.toInt(),
      fullName: json['fullName'] as String?,
      comment: json['comment']?.toString() ?? '',
      // Code cũ dùng `(json['rating'] as num).toDouble()` — ném lỗi nếu
      // rating null. Backend trả `double` nên hiếm, nhưng không đáng để crash.
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      avtUser: json['avtUser'] as String?,
    );
  }

  @override
  String toString() => 'Review($id, $fullName, $rating)';
}
