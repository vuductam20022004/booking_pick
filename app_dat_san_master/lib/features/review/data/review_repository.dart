import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'models/review.dart';
import 'models/review_vote.dart';

/// Đánh giá sân. Đổi tên từ `ReviewRepository`.
class ReviewRepository {
  ReviewRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Danh sách đánh giá của một sân.
  Future<List<Review>> fetchReviewsByCourtId(int courtId) async {
    final data = await _api.get(ApiEndpoints.reviewsByCourt(courtId)) as List<dynamic>;
    return data
        .cast<Map<String, dynamic>>()
        .map(Review.fromJson)
        .toList();
  }

  /// Gửi một đánh giá mới.
  ///
  /// ĐÃ SỬA: code cũ POST vào `$baseUrl/create` tức `/api/reviews/create`,
  /// nhưng backend chỉ có `@PostMapping` ở gốc `/api/reviews` -> mọi lần gửi
  /// đánh giá đều thất bại. Nay dùng [ApiEndpoints.reviews].
  Future<bool> submitReview(ReviewVote review) async {
    try {
      await _api.post(ApiEndpoints.reviews, body: review.toJson());
      return true;
    } on ApiException catch (e) {
      debugPrint('[Review] Gui danh gia that bai: $e');
      return false;
    }
  }
}
