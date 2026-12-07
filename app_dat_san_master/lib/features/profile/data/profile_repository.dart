import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import 'models/user.dart';

/// Thông tin người dùng đang đăng nhập. Đổi tên từ `ProfileRepository`.
///
/// Header `Authorization: Bearer <token>` do [ApiClient] tự gắn, nên file này
/// không còn đụng tới SharedPreferences nữa.
class ProfileRepository {
  ProfileRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  Future<User> fetchProfile() async {
    final data = await _api.get(ApiEndpoints.profile);
    return User.fromJson(data as Map<String, dynamic>);
  }

  /// Đẩy FCM token của thiết bị lên backend để nhận push notification.
  Future<void> updateFcmToken({required int userId, required String fcmToken}) async {
    await _api.put(
      ApiEndpoints.fcmToken(userId),
      body: {'fcmToken': fcmToken},
    );
  }
}
