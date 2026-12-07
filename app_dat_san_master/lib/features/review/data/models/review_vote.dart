/// Body gửi lên khi người dùng đánh giá sân.
/// Đổi tên từ `ReviewVote` (hậu tố "Model" là thừa khi đã ở trong models/).
class ReviewVote {
  final int sanId;
  final int userId;
  final String binhLuan;
  final double soSao;

  ReviewVote({
    required this.sanId,
    required this.userId,
    required this.binhLuan,
    required this.soSao,
  });

  factory ReviewVote.fromJson(Map<String, dynamic> json) {
    return ReviewVote(
      sanId: json['san_id'] as int,
      userId: json['user_id'] as int,
      binhLuan: json['binhLuan'] as String? ?? '',
      soSao: (json['soSao'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Key giữ đúng snake_case `san_id` / `user_id` vì backend
  /// (`ReviewRequest`) đang nhận đúng tên đó.
  Map<String, dynamic> toJson() => {
        'san_id': sanId,
        'user_id': userId,
        'binhLuan': binhLuan,
        'soSao': soSao,
      };

  @override
  String toString() => toJson().toString();
}
