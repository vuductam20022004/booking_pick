import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import 'owner_token_storage.dart';

/// Repository chuyên biệt cho Cổng Chủ sân (`/api/chu-san/*` và `/api/owner/*`).
/// Luôn gắn JWT của Chủ sân từ [OwnerTokenStorage], không dùng chung token khách hàng.
class OwnerRepository {
  OwnerRepository({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;
  final String _baseUrl;

  // ------------------------------------------------------------------ Auth

  Future<OwnerSession> login({
    required String email,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/api/chu-san/login',
      auth: false,
      body: {'email': email.trim(), 'password': password},
    );
    final map = Map<String, dynamic>.from(data as Map);
    final session = OwnerSession(
      id: (map['chuSanId'] as num?)?.toInt() ?? (map['id'] as num?)?.toInt() ?? 0,
      email: (map['email'] ?? email).toString(),
      fullName: (map['fullName'] ?? 'Chủ sân').toString(),
      token: (map['token'] ?? '').toString(),
    );
    if (session.token.isEmpty) {
      throw const ApiException(
        statusCode: 401,
        message: 'Không nhận được token đăng nhập Chủ sân.',
      );
    }
    await OwnerTokenStorage.save(session);
    return session;
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String diaChi,
  }) async {
    await _request(
      'POST',
      '/api/chu-san/register',
      auth: false,
      body: {
        'fullName': fullName.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
        'diaChi': diaChi.trim(),
      },
    );
  }

  Future<void> logout() => OwnerTokenStorage.clear();

  // ------------------------------------------------------------------ Dashboard

  Future<Map<String, dynamic>> fetchDashboard() async {
    final data = await _request('GET', '/api/owner/dashboard');
    return Map<String, dynamic>.from(data as Map);
  }

  // ------------------------------------------------------------------ Clubs

  Future<List<Map<String, dynamic>>> fetchClubs() async {
    final data = await _request('GET', '/api/owner/clubs');
    return _asMapList(data);
  }

  Future<Map<String, dynamic>> createClub(Map<String, dynamic> payload) async {
    final data = await _request('POST', '/api/owner/clubs', body: payload);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> updateClub(
    int clubId,
    Map<String, dynamic> payload,
  ) async {
    final data = await _request(
      'PUT',
      '/api/owner/clubs/$clubId',
      body: payload,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  // ------------------------------------------------------------------ Bookings

  Future<List<Map<String, dynamic>>> fetchBookings({
    int? clubId,
    String? date,
    String? status,
  }) async {
    final query = <String, String>{};
    if (clubId != null) query['clubId'] = clubId.toString();
    if (date != null && date.isNotEmpty) query['date'] = date;
    if (status != null && status.isNotEmpty && status != 'ALL') {
      query['status'] = status;
    }
    final data = await _request('GET', '/api/owner/bookings', query: query);
    return _asMapList(data);
  }

  Future<Map<String, dynamic>> checkInBooking(int bookingId) async {
    final data = await _request(
      'PUT',
      '/api/owner/bookings/$bookingId/check-in',
      body: const {},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> cancelBooking(int bookingId) async {
    final data = await _request(
      'PUT',
      '/api/owner/bookings/$bookingId/cancel',
      body: const {},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> updateBookingNote(
    int bookingId,
    String note,
  ) async {
    final data = await _request(
      'PUT',
      '/api/owner/bookings/$bookingId/note',
      body: {'note': note},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  // ------------------------------------------------------------------ Pricing

  Future<List<Map<String, dynamic>>> fetchPricing(int clubId) async {
    final data = await _request('GET', '/api/owner/clubs/$clubId/pricing');
    return _asMapList(data);
  }

  Future<void> addField(
    int clubId, {
    required String fieldName,
    required String timeRange,
    required int price,
  }) async {
    await _request(
      'POST',
      '/api/owner/clubs/$clubId/fields',
      body: {'fieldName': fieldName, 'timeRange': timeRange, 'price': price},
    );
  }

  Future<void> addTimeSlot(
    int clubId, {
    required int sanFieldId,
    required String timeRange,
    required int price,
  }) async {
    await _request(
      'POST',
      '/api/owner/clubs/$clubId/time-slots',
      body: {'sanFieldId': sanFieldId, 'timeRange': timeRange, 'price': price},
    );
  }

  Future<void> updateTimeSlot(
    int timeSlotId, {
    required String timeRange,
    required int price,
  }) async {
    await _request(
      'PUT',
      '/api/owner/time-slots/$timeSlotId',
      body: {'timeRange': timeRange, 'price': price},
    );
  }

  Future<void> deleteTimeSlot(int timeSlotId) async {
    await _request('DELETE', '/api/owner/time-slots/$timeSlotId');
  }

  // ------------------------------------------------------------------ Add-ons

  Future<List<Map<String, dynamic>>> fetchAddons(int clubId) async {
    final data = await _request('GET', '/api/owner/clubs/$clubId/addons');
    return _asMapList(data);
  }

  Future<void> createAddon(int clubId, Map<String, dynamic> payload) async {
    await _request('POST', '/api/owner/clubs/$clubId/addons', body: payload);
  }

  Future<void> updateAddon(int addonId, Map<String, dynamic> payload) async {
    await _request('PUT', '/api/owner/addons/$addonId', body: payload);
  }

  Future<void> deleteAddon(int addonId) async {
    await _request('DELETE', '/api/owner/addons/$addonId');
  }

  // ------------------------------------------------------------------ Reviews

  Future<List<Map<String, dynamic>>> fetchReviews({int? clubId}) async {
    final query = clubId == null ? null : {'clubId': clubId.toString()};
    final data = await _request('GET', '/api/owner/reviews', query: query);
    return _asMapList(data);
  }

  Future<void> replyReview(int reviewId, String reply) async {
    await _request(
      'PUT',
      '/api/owner/reviews/$reviewId/reply',
      body: {'reply': reply},
    );
  }

  // ------------------------------------------------------------------ HTTP

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool auth = true,
  }) async {
    final uri = Uri.parse('$_baseUrl$path').replace(
      queryParameters: query != null && query.isNotEmpty ? query : null,
    );
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
    if (auth) {
      final token = await OwnerTokenStorage.readToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    late http.Response response;
    switch (method) {
      case 'GET':
        response = await _http.get(uri, headers: headers).timeout(AppConfig.apiTimeout);
      case 'POST':
        response = await _http
            .post(uri, headers: headers, body: body == null ? null : jsonEncode(body))
            .timeout(AppConfig.apiTimeout);
      case 'PUT':
        response = await _http
            .put(uri, headers: headers, body: body == null ? null : jsonEncode(body))
            .timeout(AppConfig.apiTimeout);
      case 'DELETE':
        response = await _http.delete(uri, headers: headers).timeout(AppConfig.apiTimeout);
      default:
        throw UnsupportedError('Method $method');
    }

    final text = utf8.decode(response.bodyBytes);
    dynamic decoded;
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = text;
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Yêu cầu thất bại (${response.statusCode})';
      if (decoded is Map && decoded['message'] != null) {
        message = decoded['message'].toString();
      } else if (decoded is String && decoded.isNotEmpty) {
        message = decoded;
      }
      throw ApiException(statusCode: response.statusCode, message: message);
    }
    return decoded;
  }

  List<Map<String, dynamic>> _asMapList(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
