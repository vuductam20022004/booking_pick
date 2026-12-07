import 'package:flutter/foundation.dart';

/// Cấu hình môi trường của app.
///
/// Thay cho `AppConstant.baseUrl` cũ (hard-code "10.0.2.2" rải trong 13 file).
/// Giá trị đọc từ `--dart-define` nên đổi server KHÔNG cần sửa code:
///
/// ```bash
/// # Android emulator (mặc định) - 10.0.2.2 là localhost của máy host
/// flutter run
///
/// # Máy thật trong cùng wifi
/// flutter run --dart-define=API_HOST=192.168.1.10
///
/// # Server thật
/// flutter run --dart-define=API_SCHEME=https --dart-define=API_HOST=api.datsan.vn --dart-define=API_PORT=443
/// ```
class AppConfig {
  const AppConfig._();

  static const String apiScheme = String.fromEnvironment(
    'API_SCHEME',
    defaultValue: 'http',
  );

  /// 10.0.2.2 = localhost của máy host, nhìn từ Android emulator.
  /// iOS simulator dùng 127.0.0.1, máy thật dùng IP LAN của máy chạy backend.
  static const String apiHost = String.fromEnvironment(
    'API_HOST',
    defaultValue: '10.0.2.2',
  );

  static const int apiPort = int.fromEnvironment(
    'API_PORT',
    defaultValue: 8080,
  );

  /// Ví dụ: http://10.0.2.2:8080, hoặc cùng origin khi chạy Web sau Nginx (`same-origin`).
  static String get apiBaseUrl {
    if (kIsWeb && (apiHost == 'same-origin' || apiHost.isEmpty)) {
      return Uri.base.origin;
    }
    return '$apiScheme://$apiHost:$apiPort';
  }

  /// AI service chạy riêng một tiến trình (Python), nên có cổng riêng.
  /// Mặc định cùng host với backend Java vì lúc phát triển cả hai chạy
  /// trên cùng một máy; lên thật thì trỏ bằng --dart-define.
  static const String aiHost = String.fromEnvironment(
    'AI_HOST',
    defaultValue: '10.0.2.2',
  );

  static const int aiPort = int.fromEnvironment(
    'AI_PORT',
    defaultValue: 8000,
  );

  static String get aiBaseUrl {
    if (kIsWeb && (aiHost == 'same-origin' || aiHost.isEmpty)) {
      return Uri.base.origin;
    }
    return '$apiScheme://$aiHost:$aiPort';
  }

  /// AI phải gọi model rồi mới trả lời, thường 3-5 giây — dài hơn hẳn
  /// một request CRUD. Dùng chung [apiTimeout] 15 giây là sẽ cắt giữa
  /// chừng những câu trả lời bình thường.
  static const Duration aiTimeout = Duration(seconds: 60);

  /// Timeout chung cho mọi request. Trước đây chỉ BookingRepository có timeout,
  /// các service khác treo vô hạn khi server không phản hồi.
  static const Duration apiTimeout = Duration(seconds: 15);

  /// Bật log request/response ra console. Nên tắt khi build release.
  static const bool enableApiLog = bool.fromEnvironment(
    'ENABLE_API_LOG',
    defaultValue: true,
  );
}
