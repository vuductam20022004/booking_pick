import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../data/booking_history_repository.dart';

/// State lịch sử đặt sân của người dùng.
/// Đổi tên từ `BookingHistoryProvider`.
class BookingHistoryProvider with ChangeNotifier {
  BookingHistoryProvider({BookingHistoryRepository? repository})
      : _repository = repository ?? BookingHistoryRepository();

  final BookingHistoryRepository _repository;

  List<dynamic> _featuredBooked = [];
  bool _isLoading = true;
  String? _errorMessage;

  List<dynamic> get featuredBooked => _featuredBooked;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get hasError => _errorMessage != null;

  /// Không cần userId: backend trả lịch sử của người trong JWT.
  Future<void> fetchBooked() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _featuredBooked = await _repository.fetchHistory();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[BookingHistoryProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được lịch sử đặt sân.';
      debugPrint('[BookingHistoryProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }
}
