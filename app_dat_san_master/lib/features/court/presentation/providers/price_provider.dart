import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../data/court_price_repository.dart';

/// State bảng giá theo khung giờ của một sân.
class PriceProvider with ChangeNotifier {
  PriceProvider({CourtPriceRepository? repository})
      : _repository = repository ?? CourtPriceRepository();

  final CourtPriceRepository _repository;

  List<dynamic> _featuredPrices = [];
  bool _isLoading = true;
  String? _errorMessage;

  List<dynamic> get featuredPrices => _featuredPrices;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get hasError => _errorMessage != null;

  Future<void> fetchPrice(int courtId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _featuredPrices = await _repository.fetchPrices(courtId);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[PriceProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được bảng giá sân.';
      debugPrint('[PriceProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }
}
