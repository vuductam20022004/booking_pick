import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../errors/api_exception.dart';
import '../storage/token_storage.dart';

/// Lớp gọi HTTP dùng chung cho toàn bộ repository.
///
/// Gom những việc mà trước đây 13 file tự làm lại (và làm khác nhau):
///  - ghép base URL,
///  - đặt header Content-Type,
///  - tự gắn `Authorization: Bearer <token>` khi đã đăng nhập,
///  - timeout,
///  - decode UTF-8 (thiếu bước này là tiếng Việt bị lỗi font),
///  - đọc envelope lỗi của backend `{status, code, message}` thành [ApiException].
///
/// Muốn đổi sang Dio / thêm retry / thêm refresh-token thì chỉ sửa file này.
class ApiClient {
  /// [baseUrl] và [timeout] để trỏ sang service khác — hiện có AI service
  /// chạy ở cổng 8000 và cần thời gian chờ dài hơn. Vẫn dùng lại lớp này
  /// để không mất phần gắn token, decode UTF-8 và đọc envelope lỗi.
  ApiClient({http.Client? httpClient, String? baseUrl, Duration? timeout})
    : _http = httpClient ?? http.Client(),
      _baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
      _timeout = timeout ?? AppConfig.apiTimeout;

  /// Instance dùng chung cho toàn app. Repository nhận [ApiClient] qua
  /// constructor nên trong test có thể truyền bản giả (mock) vào thay thế.
  static final ApiClient instance = ApiClient();

  final http.Client _http;
  final String _baseUrl;
  final Duration _timeout;

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    bool logResponseBody = true,
  }) => _send(
    () async => _http.get(_uri(path, query), headers: await _headers()),
    logResponseBody: logResponseBody,
  );

  /// [extraHeaders] để gửi header đặc thù, ví dụ `Idempotency-Key` khi đặt sân.
  Future<dynamic> post(
    String path, {
    Object? body,
    Map<String, String>? extraHeaders,
    bool logResponseBody = true,
  }) => _send(
    () async => _http.post(
      _uri(path),
      headers: await _headers(extraHeaders),
      body: body == null ? null : jsonEncode(body),
    ),
    logResponseBody: logResponseBody,
  );

  Future<dynamic> put(String path, {Object? body}) => _send(
    () async => _http.put(
      _uri(path),
      headers: await _headers(),
      body: body == null ? null : jsonEncode(body),
    ),
  );

  Future<dynamic> delete(String path) =>
      _send(() async => _http.delete(_uri(path), headers: await _headers()));

  void close() => _http.close();

  // ---------------------------------------------------------------- nội bộ

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$_baseUrl$path');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers([Map<String, String>? extra]) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = await TokenStorage.read();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (extra != null) headers.addAll(extra);
    return headers;
  }

  /// Chạy request, dịch mọi kết quả xấu thành [ApiException].
  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    bool logResponseBody = true,
  }) async {
    http.Response response;
    try {
      response = await request().timeout(_timeout);
    } on TimeoutException catch (e) {
      throw ApiException.timeout(_timeout.inSeconds, e);
    } catch (e) {
      throw ApiException.network(e);
    }

    // Luôn decode UTF-8, không dùng response.body (dùng latin1 khi thiếu charset).
    final rawBody = utf8.decode(response.bodyBytes, allowMalformed: true);

    if (AppConfig.enableApiLog) {
      final requestLabel =
          '[API] ${response.statusCode} ${response.request?.url}';
      if (logResponseBody) {
        debugPrint(
          '$requestLabel -> '
          '${rawBody.length > 300 ? '${rawBody.substring(0, 300)}...' : rawBody}',
        );
      } else {
        debugPrint(requestLabel);
      }
    }

    final decoded = _tryDecodeJson(rawBody);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    throw ApiException(
      statusCode: response.statusCode,
      message:
          _extractMessage(decoded) ??
          'Lỗi từ server (HTTP ${response.statusCode})',
      code: decoded is Map<String, dynamic> ? decoded['code'] as String? : null,
    );
  }

  dynamic _tryDecodeJson(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      // Một số endpoint trả text thuần, ví dụ /api/user/logout.
      return body;
    }
  }

  String? _extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return message;
    }
    if (decoded is String && decoded.isNotEmpty) return decoded;
    return null;
  }
}
