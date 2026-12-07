import 'dart:async';
import 'dart:js_interop';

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

@JS('XMLHttpRequest')
extension type _JSXmlHttpRequest._(JSObject _) implements JSObject {
  external factory _JSXmlHttpRequest();

  external void open(String method, String url, [bool async]);
  external void setRequestHeader(String name, String value);
  external void send([JSAny? body]);
  external void abort();

  external int get readyState;
  external int get status;
  external String get responseText;

  external set onreadystatechange(JSFunction? handler);
  external set onprogress(JSFunction? handler);
  external set onload(JSFunction? handler);
  external set onerror(JSFunction? handler);
  external set onabort(JSFunction? handler);
}

/// Transport SSE đọc chunk tăng dần qua `XMLHttpRequest.onprogress` trên Flutter Web.
/// Không bị chặn chờ đóng kết nối như `package:http` BrowserClient.
Stream<String> openSseTextStream({
  required String method,
  required Uri uri,
  required Map<String, String> headers,
  String? body,
  SseCancelToken? cancelToken,
  http.Client? httpClient,
}) {
  late final StreamController<String> controller;
  final xhr = _JSXmlHttpRequest();
  var seenLength = 0;
  var closed = false;

  void finish() {
    if (closed) return;
    closed = true;
    if (!controller.isClosed) {
      controller.close();
    }
  }

  void fail(Object error) {
    if (closed) return;
    closed = true;
    if (!controller.isClosed) {
      controller.addError(error);
      controller.close();
    }
    try {
      xhr.abort();
    } catch (_) {}
  }

  void emitDelta() {
    if (closed) return;
    final state = xhr.readyState;
    if (state < 2) return;

    final status = xhr.status;
    if (status >= 300 || (state == 4 && status != 0 && status < 200)) {
      fail(SseHttpException(status));
      return;
    }

    if (status >= 200 && status < 300) {
      final full = xhr.responseText;
      if (full.length > seenLength) {
        final delta = full.substring(seenLength);
        seenLength = full.length;
        if (!controller.isClosed) {
          controller.add(delta);
        }
      }
    }
  }

  controller = StreamController<String>(
    onListen: () {
      if (cancelToken?.isCancelled ?? false) {
        finish();
        return;
      }

      xhr.open(method, uri.toString(), true);
      headers.forEach((key, value) => xhr.setRequestHeader(key, value));

      xhr.onreadystatechange = (([JSAny? _]) {
        emitDelta();
        if (xhr.readyState == 4 && !closed) {
          if (xhr.status == 0) {
            fail(StateError('SSE connection aborted or unavailable'));
          } else {
            finish();
          }
        }
      }).toJS;

      xhr.onprogress = (([JSAny? _]) {
        emitDelta();
      }).toJS;

      xhr.onload = (([JSAny? _]) {
        emitDelta();
        finish();
      }).toJS;

      xhr.onerror = (([JSAny? _]) {
        fail(StateError('SSE network error'));
      }).toJS;

      xhr.onabort = (([JSAny? _]) {
        finish();
      }).toJS;

      cancelToken?.bind(() {
        try {
          xhr.abort();
        } catch (_) {}
        finish();
      });

      if (body != null) {
        xhr.send(body.toJS);
      } else {
        xhr.send();
      }
    },
    onCancel: () {
      try {
        xhr.abort();
      } catch (_) {}
      finish();
    },
  );

  return controller.stream;
}
