import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/storage/token_storage.dart';

/// Đăng nhập / đăng ký / đăng xuất.
///
/// Gộp 2 file cũ `service/loginUser.dart` (vốn là một hàm top-level, không
/// phải class) và `service/AuthRepository.dart`.
class AuthRepository {
  AuthRepository({ApiClient? apiClient}) : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  /// Đăng nhập, lưu JWT vào [TokenStorage] nếu thành công.
  ///
  /// Trả về true/false. Backend trả HTTP 401 khi sai mật khẩu nên [ApiException]
  /// được bắt tại đây và chuyển thành `false`.
  Future<bool> login({required String email, required String password}) async {
    try {
      final data = await _api.post(
        ApiEndpoints.login,
        body: {'email': email, 'password': password},
      );

      final token = data is Map<String, dynamic> ? data['token'] as String? : null;
      if (token == null || token.isEmpty) {
        debugPrint('[Auth] Dang nhap that bai: khong co token trong response');
        return false;
      }

      await TokenStorage.save(token);
      return true;
    } on ApiException catch (e) {
      debugPrint('[Auth] Dang nhap that bai: $e');
      return false;
    }
  }

  /// Đăng ký tài khoản mới.
  ///
  /// Ném [ApiException] khi thất bại để UI đọc được `message` của backend
  /// (ví dụ "Email đã được sử dụng!") và hiện đúng câu đó cho người dùng —
  /// code cũ chỉ trả `false` nên màn hình không biết lý do.
  Future<bool> register({
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) async {
    final data = await _api.post(
      ApiEndpoints.register,
      body: {
        'fullName': fullName,
        'phone': phone,
        'email': email,
        'matKhau': password,
      },
    );

    return data is Map<String, dynamic> && data['success'] == true;
  }

  /// Đăng xuất: gọi backend cho đúng luồng rồi xoá token ở máy.
  ///
  /// JWT là stateless nên kể cả API lỗi thì vẫn phải xoá token local,
  /// vì vậy [TokenStorage.clear] nằm trong `finally`.
  Future<void> logout() async {
    try {
      await _api.post(ApiEndpoints.logout);
    } on ApiException catch (e) {
      debugPrint('[Auth] Goi API logout that bai (van xoa token local): $e');
    } finally {
      await TokenStorage.clear();
    }
  }
}
