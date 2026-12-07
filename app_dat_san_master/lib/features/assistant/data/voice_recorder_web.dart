import 'dart:js_interop';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:record/record.dart';

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(JSString url);

class VoiceRecorderBackend {
  Future<void> start(AudioRecorder recorder) async {
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: '',
    );
  }

  Future<Uint8List?> finish(AudioRecorder recorder, int maxBytes) async {
    final url = await recorder.stop();
    if (url == null || url.isEmpty) return null;
    try {
      final res = await http.get(Uri.parse(url));
      if (res.statusCode != 200) return null;
      final bytes = res.bodyBytes;
      if (bytes.length <= 44 || bytes.length > maxBytes) return null;
      return bytes;
    } finally {
      if (url.startsWith('blob:')) {
        try {
          _revokeObjectUrl(url.toJS);
        } catch (_) {}
      }
    }
  }

  Future<void> cancel(AudioRecorder recorder) async {
    await recorder.cancel();
  }

  Future<void> discard() async {}
}
