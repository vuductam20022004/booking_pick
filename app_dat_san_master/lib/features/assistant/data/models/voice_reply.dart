import 'dart:convert';
import 'dart:typed_data';

import 'assistant_models.dart';

class VoiceReply {
  const VoiceReply({
    required this.transcript,
    required this.reply,
    this.wav,
    this.audioUnavailable = false,
    this.confirmationId,
    this.decision,
  });

  final String transcript;
  final AssistantReply reply;
  final Uint8List? wav;
  final bool audioUnavailable;
  final String? confirmationId;
  final String? decision;

  factory VoiceReply.fromJson(Map<String, dynamic> json) {
    final audio = json['audio'];
    final confirmation = json['confirmation'];
    final audioStatus = json['audio_status'];
    Uint8List? wav;
    if (audioStatus == 'ok' && audio is Map && audio['format'] == 'wav') {
      final data = audio['data'];
      if (data is String && data.isNotEmpty) {
        try {
          wav = base64Decode(data);
        } on FormatException {
          // A malformed WAV payload should still let the customer read the reply.
        }
      }
    }
    return VoiceReply(
      transcript: json['transcript'] as String,
      reply: AssistantReply.fromJson(json['reply'] as Map<String, dynamic>),
      wav: wav,
      audioUnavailable:
          audioStatus == 'unavailable' || (audioStatus == 'ok' && wav == null),
      confirmationId:
          confirmation is Map ? confirmation['id'] as String? : null,
      decision:
          confirmation is Map ? confirmation['decision'] as String? : null,
    );
  }
}
