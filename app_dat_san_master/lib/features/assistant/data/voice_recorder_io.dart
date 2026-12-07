import 'dart:io';
import 'dart:typed_data';

import 'package:record/record.dart';

class VoiceRecorderBackend {
  Directory? _directory;

  Future<void> start(AudioRecorder recorder) async {
    final directory = await Directory.systemTemp.createTemp('datsan-voice-');
    _directory = directory;
    try {
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: _recordingFile(directory).path,
      );
    } catch (_) {
      await discard();
      rethrow;
    }
  }

  Future<Uint8List?> finish(AudioRecorder recorder, int maxBytes) async {
    final directory = _directory;
    try {
      final path = await recorder.stop();
      if (directory == null || path == null) return null;
      final file = _recordingFile(directory);
      if (!await file.exists()) return null;
      final size = await file.length();
      if (size <= 44 || size > maxBytes) return null;
      return await file.readAsBytes();
    } finally {
      await discard();
    }
  }

  Future<void> cancel(AudioRecorder recorder) async {
    try {
      await recorder.cancel();
    } finally {
      await discard();
    }
  }

  Future<void> discard() async {
    final directory = _directory;
    _directory = null;
    if (directory == null) return;
    try {
      final file = _recordingFile(directory);
      if (await file.exists()) await file.delete();
      if (await directory.exists()) await directory.delete();
    } on FileSystemException {
      // Hệ điều hành có thể tự dọn thư mục tạm.
    }
  }

  File _recordingFile(Directory directory) =>
      File('${directory.path}${Platform.pathSeparator}turn.wav');
}
