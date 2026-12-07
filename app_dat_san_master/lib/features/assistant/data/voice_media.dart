import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'voice_recorder_backend.dart';

class VoiceMedia {
  static const maxRecording = Duration(seconds: 30);
  static const _maxAudioBytes = 2 * 1024 * 1024;

  final VoiceRecorderBackend _backend = VoiceRecorderBackend();
  AudioRecorder? _recorder;
  AudioPlayer? _player;
  bool _closed = false;

  Future<bool> start() async {
    await stopPlayback();
    if (_closed) return false;
    final recorder = _recorder ??= AudioRecorder();
    if (!await recorder.hasPermission() || _closed) return false;

    await _backend.start(recorder);
    if (_closed) {
      await _backend.cancel(recorder);
      return false;
    }
    return true;
  }

  Future<Uint8List?> finish() async {
    final recorder = _recorder;
    if (recorder == null || _closed) {
      await _backend.discard();
      return null;
    }
    return _backend.finish(recorder, _maxAudioBytes);
  }

  Future<void> cancel() async {
    final recorder = _recorder;
    if (recorder == null) {
      await _backend.discard();
      return;
    }
    await _backend.cancel(recorder);
  }

  Future<void> play(Uint8List wav) async {
    if (_closed) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.play(BytesSource(wav, mimeType: 'audio/wav'));
    } catch (e) {
      // Trình duyệt có thể chặn autoplay nếu mất cử chỉ người dùng.
      debugPrint('[VoiceMedia] Khong phat duoc audio: $e');
    }
  }

  Future<void> stopPlayback() async {
    try {
      await _player?.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _closed = true;
    try {
      await Future.wait([
        if (_recorder != null) _recorder!.dispose(),
        if (_player != null) _player!.dispose(),
      ]);
    } finally {
      await _backend.discard();
    }
  }
}
