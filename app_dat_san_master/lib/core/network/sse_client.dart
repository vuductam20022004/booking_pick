import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'sse_stream_transport.dart';

/// Một sự kiện nhận từ luồng Server-Sent Events (SSE).
class SseEvent {
  final String event;
  final String data;

  const SseEvent({required this.event, required this.data});

  Map<String, dynamic>? get jsonData {
    try {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }
}

/// Điều khiển vòng đời một kết nối SSE GET có tự nối lại khi đứt mạng.
class SseSubscription {
  final Uri _uri;
  final bool _requireAuth;
  final void Function(SseEvent event) _onEvent;
  final void Function(bool connected)? _onConnectionChanged;

  SseCancelToken? _cancelToken;
  Timer? _reconnectTimer;
  bool _closed = false;
  int _attempt = 0;

  SseSubscription._({
    required Uri uri,
    required bool requireAuth,
    required void Function(SseEvent event) onEvent,
    void Function(bool connected)? onConnectionChanged,
  })  : _uri = uri,
        _requireAuth = requireAuth,
        _onEvent = onEvent,
        _onConnectionChanged = onConnectionChanged {
    unawaited(_connect());
  }

  Future<void> _connect() async {
    if (_closed) return;
    String? token;
    try {
      token = await TokenStorage.read();
    } catch (_) {
      token = null;
    }
    if (_closed) return;
    if (_requireAuth && (token == null || token.isEmpty)) {
      _onConnectionChanged?.call(false);
      return;
    }

    final cancelToken = SseCancelToken();
    _cancelToken = cancelToken;
    var connectedSignaled = false;
    var stopReconnect = false;

    try {
      final headers = <String, String>{
        'Accept': 'text/event-stream',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final textStream = openSseTextStream(
        method: 'GET',
        uri: _uri,
        headers: headers,
        cancelToken: cancelToken,
      );

      await for (final event in SseClient.parseTextStream(textStream)) {
        if (_closed) break;
        if (!connectedSignaled) {
          connectedSignaled = true;
          _attempt = 0;
          _onConnectionChanged?.call(true);
        }
        _onEvent(event);
      }
    } on SseHttpException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        stopReconnect = true;
      }
    } catch (_) {
      // Lỗi mạng tạm thời -> nối lại theo backoff bên dưới.
    } finally {
      if (identical(_cancelToken, cancelToken)) {
        _cancelToken = null;
      }
      if (!_closed) {
        _onConnectionChanged?.call(false);
        if (!stopReconnect) {
          _scheduleReconnect();
        }
      }
    }
  }

  void _scheduleReconnect() {
    if (_closed) return;
    _reconnectTimer?.cancel();
    final delaySeconds = (1 << _attempt.clamp(0, 4)) * 2;
    _attempt++;
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      unawaited(_connect());
    });
  }

  void cancel() {
    _closed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cancelToken?.cancel();
    _cancelToken = null;
  }
}

/// Client SSE chạy được trên cả Mobile/IO lẫn Flutter Web (streaming thực sự qua XHR).
class SseClient {
  const SseClient._();

  static SseSubscription connect({
    required String path,
    String? baseUrl,
    bool requireAuth = false,
    required void Function(SseEvent event) onEvent,
    void Function(bool connected)? onConnectionChanged,
  }) {
    final uri = Uri.parse('${baseUrl ?? AppConfig.apiBaseUrl}$path');
    return SseSubscription._(
      uri: uri,
      requireAuth: requireAuth,
      onEvent: onEvent,
      onConnectionChanged: onConnectionChanged,
    );
  }

  /// Mở luồng POST SSE (dùng cho `/chat/stream` của AI Service).
  static Stream<SseEvent> postStream({
    required String path,
    required Object body,
    String? baseUrl,
    http.Client? httpClient,
  }) async* {
    String? token;
    try {
      token = await TokenStorage.read();
    } catch (_) {
      token = null;
    }
    final uri = Uri.parse('${baseUrl ?? AppConfig.aiBaseUrl}$path');
    final headers = <String, String>{
      'Accept': 'text/event-stream',
      'Content-Type': 'application/json; charset=utf-8',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    try {
      final textStream = openSseTextStream(
        method: 'POST',
        uri: uri,
        headers: headers,
        body: jsonEncode(body),
        httpClient: httpClient,
      );
      yield* parseTextStream(textStream);
    } on SseHttpException catch (e) {
      throw http.ClientException('SSE HTTP ${e.statusCode}', uri);
    }
  }

  /// Phân tích byte stream UTF-8 chuẩn SSE thành các [SseEvent].
  static Stream<SseEvent> parseStream(Stream<List<int>> byteStream) {
    return parseTextStream(byteStream.transform(utf8.decoder));
  }

  /// Phân tích từng chunk chuỗi tăng dần thành các [SseEvent] mà không chờ EOF.
  static Stream<SseEvent> parseTextStream(Stream<String> chunks) async* {
    var buffer = '';
    var eventName = 'message';
    final dataLines = <String>[];

    SseEvent? processLine(String rawLine) {
      final line =
          rawLine.endsWith('\r')
              ? rawLine.substring(0, rawLine.length - 1)
              : rawLine;
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final event = SseEvent(event: eventName, data: dataLines.join('\n'));
          dataLines.clear();
          eventName = 'message';
          return event;
        }
        eventName = 'message';
        return null;
      }
      if (line.startsWith(':')) {
        return null;
      }
      if (line.startsWith('event:')) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        final raw = line.substring(5);
        dataLines.add(raw.startsWith(' ') ? raw.substring(1) : raw);
      }
      return null;
    }

    await for (final chunk in chunks) {
      buffer += chunk;
      while (true) {
        final nl = buffer.indexOf('\n');
        if (nl < 0) break;
        final line = buffer.substring(0, nl);
        buffer = buffer.substring(nl + 1);
        final event = processLine(line);
        if (event != null) yield event;
      }
    }

    if (buffer.isNotEmpty) {
      final event = processLine(buffer);
      if (event != null) yield event;
    }
    if (dataLines.isNotEmpty) {
      yield SseEvent(event: eventName, data: dataLines.join('\n'));
    }
  }
}
