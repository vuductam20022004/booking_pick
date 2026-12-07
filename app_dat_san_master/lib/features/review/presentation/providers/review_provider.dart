import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../data/models/review.dart';
import '../../data/models/review_vote.dart';
import '../../data/review_repository.dart';

/// State danh sách đánh giá + gửi đánh giá mới.
class ReviewProvider with ChangeNotifier {
  ReviewProvider({ReviewRepository? repository})
      : _repository = repository ?? ReviewRepository();

  /// Code cũ khai báo HAI field `_reviewService` và `_service` cùng trỏ tới
  /// `ReviewRepository` — nay chỉ còn một.
  final ReviewRepository _repository;

  List<Review> _reviews = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<Review> get reviews => _reviews;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  /// Số sao trung bình, 0.0 khi chưa có đánh giá nào.
  double get averageRating {
    if (_reviews.isEmpty) return 0.0;
    final total = _reviews.fold<double>(0.0, (sum, review) => sum + review.rating);
    return total / _reviews.length;
  }

  Future<void> fetchReviews(int courtId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _reviews = await _repository.fetchReviewsByCourtId(courtId);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[ReviewProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được danh sách đánh giá.';
      debugPrint('[ReviewProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Gửi đánh giá rồi tải lại danh sách từ server.
  Future<bool> submitReview(ReviewVote reviewVote, int courtId) async {
    final success = await _repository.submitReview(reviewVote);
    if (success) {
      await fetchReviews(courtId);
    }
    return success;
  }
}
