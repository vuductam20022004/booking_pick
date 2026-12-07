import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class SseHttpException implements Exception {
  final int statusCode;

  const SseHttpException(this.statusCode);

  @override
  String toString() => 'SseHttpException($statusCode)';
}

class SseCancelToken {
  bool _cancelled = false;
  void Function()? _onCancel;

  bool get isCancelled => _cancelled;

  void bind(void Function() onCancel) {
    _onCancel = onCancel;
    if (_cancelled) {
      onCancel();
    }
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _onCancel?.call();
  }
}

/// Transport SSE dùng `package:http` cho nền tảng IO (Android/iOS/Desktop/VM).
Stream<String> openSseTextStream({
  required String method,
  required Uri uri,
  required Map<String, String> headers,
  String? body,
  SseCancelToken? cancelToken,
  http.Client? httpClient,
}) async* {
  final ownsClient = httpClient == null;
  final client = httpClient ?? http.Client();
  cancelToken?.bind(client.close);

  try {
    final request = http.Request(method, uri);
    request.headers.addAll(headers);
    if (body != null) {
      request.body = body;
    }
    final response = await client.send(request);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw SseHttpException(response.statusCode);
    }
    yield* response.stream.transform(utf8.decoder);
  } finally {
    if (ownsClient) {
      client.close();
    }
  }
}
