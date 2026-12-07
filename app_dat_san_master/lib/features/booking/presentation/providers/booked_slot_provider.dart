import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../data/booked_slot_repository.dart';

/// State các khung giờ đã có người đặt của một sân.
/// Đổi tên từ `BookedSlotProvider`.
class BookedSlotProvider with ChangeNotifier {
  BookedSlotProvider({BookedSlotRepository? repository})
      : _repository = repository ?? BookedSlotRepository();

  final BookedSlotRepository _repository;

  List<dynamic> _featuredOrderSlot = [];
  bool _isLoading = true;
  String? _errorMessage;

  List<dynamic> get featuredOrderSlot => _featuredOrderSlot;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get hasError => _errorMessage != null;

  Future<void> fetchOrderSlot(int clubId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _featuredOrderSlot = await _repository.fetchBookedSlots(clubId);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[BookedSlotProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được danh sách khung giờ đã đặt.';
      debugPrint('[BookedSlotProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }
}
