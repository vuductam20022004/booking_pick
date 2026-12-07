import 'dart:convert';

import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OwnerSession {
  final int id;
  final String email;
  final String fullName;
  final String token;

  const OwnerSession({
    required this.id,
    required this.email,
    required this.fullName,
    required this.token,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'fullName': fullName,
    'token': token,
  };

  factory OwnerSession.fromJson(Map<String, dynamic> json) => OwnerSession(
    id: (json['id'] as num?)?.toInt() ?? 0,
    email: (json['email'] ?? '').toString(),
    fullName: (json['fullName'] ?? 'Chủ sân').toString(),
    token: (json['token'] ?? '').toString(),
  );
}

/// Lưu trữ JWT & hồ sơ Chủ sân tách biệt hoàn toàn với phiên khách hàng.
class OwnerTokenStorage {
  const OwnerTokenStorage._();

  static const String _tokenKey = 'owner_auth_token';
  static const String _sessionKey = 'owner_session_json';

  static Future<void> save(OwnerSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, session.token);
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
  }

  static Future<String?> readToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<OwnerSession?> readSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final session = OwnerSession.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
      if (session.token.isEmpty || JwtDecoder.isExpired(session.token)) {
        await clear();
        return null;
      }
      return session;
    } catch (_) {
      await clear();
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_sessionKey);
  }
}
