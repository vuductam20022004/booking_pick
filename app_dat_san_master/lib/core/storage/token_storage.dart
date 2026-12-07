import 'package:flutter/foundation.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nơi duy nhất đọc/ghi JWT trong SharedPreferences.
///
/// Trước refactor chuỗi khoá `'auth_token'` được viết tay ở 5 file khác nhau
/// (login, splash, profile repo, user provider, information screen) - sai một
/// ký tự là lỗi âm thầm.
class TokenStorage {
  const TokenStorage._();

  static const String _tokenKey = 'auth_token';

  static Future<void> save(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  /// Chỉ true khi có token VÀ token chưa hết hạn.
  ///
  /// Trước đây chỉ kiểm tra "có token hay không", nên một token đã hết hạn vẫn
  /// đưa người dùng thẳng vào màn hình chính rồi mọi API lỗi 401 — nhìn như
  /// app hỏng. Nay hết hạn thì coi như chưa đăng nhập, và xoá luôn token chết.
  static Future<bool> hasValidToken() async {
    final token = await read();
    if (token == null || token.isEmpty) return false;

    try {
      if (JwtDecoder.isExpired(token)) {
        debugPrint('[TokenStorage] Token da het han, xoa va yeu cau dang nhap lai');
        await clear();
        return false;
      }
      return true;
    } catch (e) {
      // Token không phải JWT hợp lệ -> coi như chưa đăng nhập.
      debugPrint('[TokenStorage] Token khong doc duoc ($e), xoa');
      await clear();
      return false;
    }
  }

  /// Dùng khi đăng xuất.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }
}
