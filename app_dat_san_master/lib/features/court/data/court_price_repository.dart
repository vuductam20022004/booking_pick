import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

/// Bảng giá theo khung giờ của một sân. Đổi tên từ `CourtPriceRepository`.
class CourtPriceRepository {
  CourtPriceRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  Future<List<dynamic>> fetchPrices(int courtId) async {
    final data = await _api.get(ApiEndpoints.courtPrices(courtId));
    return data as List<dynamic>;
  }
}
