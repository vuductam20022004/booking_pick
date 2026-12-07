import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

/// Các khung giờ đã có người đặt của một sân (để khoá slot trên lưới chọn giờ).
/// Đổi tên từ `BookedSlotRepository`.
class BookedSlotRepository {
  BookedSlotRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  Future<List<dynamic>> fetchBookedSlots(int clubId) async {
    final data = await _api.get(
      ApiEndpoints.bookedFields,
      query: {'clubId': clubId.toString()},
    );
    return data as List<dynamic>;
  }
}
