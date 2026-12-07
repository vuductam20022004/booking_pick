import 'dart:convert';
import 'dart:typed_data';

import '../../../core/config/app_config.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/sse_client.dart';
import '../../../core/services/location_service.dart';
import 'models/assistant_models.dart';
import 'models/voice_reply.dart';

/// Sự kiện streaming trả về từ `POST /chat/stream`.
class AssistantStreamEvent {
  final String? statusText;
  final String? tokenText;
  final AssistantReply? reply;

  const AssistantStreamEvent._({
    this.statusText,
    this.tokenText,
    this.reply,
  });

  const AssistantStreamEvent.status(String text) : this._(statusText: text);
  const AssistantStreamEvent.token(String text) : this._(tokenText: text);
  const AssistantStreamEvent.done(AssistantReply reply) : this._(reply: reply);
}

/// Gọi AI service (Python, cổng 8000/8001).
///
/// Dùng lại [ApiClient] chứ không tự gọi http: trợ lý cần đúng những thứ lớp
/// đó đã làm — gắn `Authorization` để hỏi giá được, decode UTF-8 để tiếng
/// Việt không vỡ, và dịch lỗi thành [ApiException] có câu chữ cho người dùng.
class AssistantRepository {
  AssistantRepository({ApiClient? apiClient})
    : _hasCustomClient = apiClient != null,
      _api =
          apiClient ??
          ApiClient(baseUrl: AppConfig.aiBaseUrl, timeout: AppConfig.aiTimeout);

  final bool _hasCustomClient;
  final ApiClient _api;

  static const String _chatPath = '/chat';
  static const String _chatStreamPath = '/chat/stream';
  static const String _voicePath = '/voice/chat';
  static const int _maxHistoryTurns = 16;

  /// [history] là các lượt TRƯỚC lượt hiện tại, cũ nhất đứng đầu.
  Future<AssistantReply> send(
    String message, {
    List<ChatTurn> history = const [],
    LocationResult? location,
  }) async {
    final data = await _api.post(
      _chatPath,
      logResponseBody: false,
      body: {
        'message': message,
        'history': _historyJson(history),
        if (location?.ok == true) 'location': _locationJson(location!),
      },
    );

    return AssistantReply.fromJson((data as Map).cast<String, dynamic>());
  }

  /// Gửi tin nhắn qua SSE `/chat/stream` để hiển thị chữ dần theo thời gian thực.
  /// Tự động fallback về `POST /chat` nếu đang dùng custom/mock client hoặc SSE lỗi.
  Stream<AssistantStreamEvent> sendStream(
    String message, {
    List<ChatTurn> history = const [],
    LocationResult? location,
    String? sessionId,
  }) async* {
    if (_hasCustomClient) {
      final reply = await send(
        message,
        history: history,
        location: location,
      );
      yield AssistantStreamEvent.done(reply);
      return;
    }

    final body = {
      'message': message,
      'history': _historyJson(history),
      if (location?.ok == true) 'location': _locationJson(location!),
      if (sessionId != null && sessionId.isNotEmpty) 'session_id': sessionId,
    };

    var completed = false;
    try {
      await for (final event in SseClient.postStream(
        path: _chatStreamPath,
        body: body,
        baseUrl: AppConfig.aiBaseUrl,
      )) {
        final payload = event.jsonData;
        if (payload == null) continue;
        switch (event.event) {
          case 'status':
            final text = payload['text']?.toString();
            if (text != null && text.isNotEmpty) {
              yield AssistantStreamEvent.status(text);
            }
          case 'token':
            final text = payload['text']?.toString();
            if (text != null && text.isNotEmpty) {
              yield AssistantStreamEvent.token(text);
            }
          case 'done':
            completed = true;
            yield AssistantStreamEvent.done(AssistantReply.fromJson(payload));
          case 'error':
            throw ApiException(
              statusCode: 500,
              message:
                  payload['message']?.toString() ??
                  'Mình chưa xử lý được yêu cầu này. Bạn thử lại nhé.',
            );
        }
      }
    } on ApiException {
      rethrow;
    } catch (_) {
      if (!completed) {
        final fallback = await send(
          message,
          history: history,
          location: location,
        );
        yield AssistantStreamEvent.done(fallback);
      }
    }
  }

  Future<VoiceReply> sendVoice(
    Uint8List wav, {
    List<ChatTurn> history = const [],
    String? pendingConfirmationId,
    LocationResult? location,
  }) async {
    final data = await _api.post(
      _voicePath,
      logResponseBody: false,
      body: {
        'audio_format': 'wav',
        'audio_base64': base64Encode(wav),
        'history': _historyJson(history),
        'speak': true,
        if (location?.ok == true && pendingConfirmationId == null)
          'location': _locationJson(location!),
        if (pendingConfirmationId != null)
          'pending_confirmation_id': pendingConfirmationId,
      },
    );

    return VoiceReply.fromJson((data as Map).cast<String, dynamic>());
  }

  Map<String, double> _locationJson(LocationResult location) => {
    'lat': location.latitude!,
    'lng': location.longitude!,
  };

  List<Map<String, String>> _historyJson(List<ChatTurn> history) {
    final sent = history.where((turn) => !turn.isPending).toList();
    final recent =
        sent.length <= _maxHistoryTurns
            ? sent
            : sent.sublist(sent.length - _maxHistoryTurns);

    return recent.map((turn) => turn.toApiJson()).toList();
  }
}
