import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

/// Lịch sử đặt sân của người đang đăng nhập. Đổi tên từ `BookingHistoryRepository`.
class BookingHistoryRepository {
  BookingHistoryRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Không cần truyền userId: backend lấy từ JWT mà [ApiClient] tự gắn.
  Future<List<dynamic>> fetchHistory() async {
    final data = await _api.get(ApiEndpoints.bookingHistory);
    return data as List<dynamic>;
  }
}
