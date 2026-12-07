import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

/// Truy cập dữ liệu sân.
///
/// Đổi tên từ `CourtRepository`. Phần ghép URL / decode / bắt lỗi đã chuyển sang
/// [ApiClient] nên file này chỉ còn khai báo "gọi endpoint nào".
class CourtRepository {
  CourtRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Danh sách sân.
  ///
  /// Tạm trả `List<dynamic>` (list of Map) y như trước để UI hiện tại không
  /// phải sửa. Khi chuyển sang model có kiểu thì đổi thành:
  /// `return (await _api.get(...) as List).map(San.fromJson).toList();`
  Future<List<dynamic>> fetchCourts() async {
    final data = await _api.get(ApiEndpoints.courts);
    return data as List<dynamic>;
  }

  /// Danh sách sân kèm `khoangCachKm`, đã được BACKEND sắp xếp gần trước.
  ///
  /// Không sắp xếp lại ở client: thứ tự do server quyết, để app và AI agent
  /// nhìn cùng một danh sách — giống cách giá đã làm với `/quote`.
  ///
  /// Sân chưa có toạ độ: không truyền [banKinhKm] thì vẫn nằm trong kết quả, ở
  /// cuối, và thiếu hẳn key `khoangCachKm`; có truyền bán kính thì bị loại.
  Future<List<dynamic>> fetchCourtsNearby({
    required double lat,
    required double lng,
    double? banKinhKm,
  }) async {
    final data = await _api.get(
      ApiEndpoints.courtsNearby(lat: lat, lng: lng, banKinhKm: banKinhKm),
    );
    return data as List<dynamic>;
  }
}
