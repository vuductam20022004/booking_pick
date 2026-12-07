/// Lỗi phát sinh khi gọi API.
///
/// Backend trả về envelope `{status, success, code, message}` khi lỗi, nên
/// [message] thường đã là câu tiếng Việt hiển thị được cho người dùng.
class ApiException implements Exception {
  /// HTTP status. `0` nghĩa là lỗi mạng / timeout, chưa tới được server.
  final int statusCode;

  /// Câu hiển thị CHO NGƯỜI DÙNG. Phải sạch, không chứa tên class hay
  /// stack trace — chi tiết kỹ thuật để ở [debugDetail].
  final String message;

  /// Mã lỗi nghiệp vụ của backend (ErrorCode), ví dụ "1001" = email đã dùng.
  final String? code;

  /// Chi tiết kỹ thuật, CHỈ dùng để ghi log.
  ///
  /// Trước đây phần này bị nối thẳng vào [message] nên màn hình lỗi hiện ra
  /// nguyên văn "TimeoutException after 0:00:15.000000: Future not completed"
  /// cho người dùng cuối đọc.
  final String? debugDetail;

  const ApiException({
    required this.statusCode,
    required this.message,
    this.code,
    this.debugDetail,
  });

  /// Lỗi mạng: mất kết nối, DNS sai, timeout...
  factory ApiException.network([Object? cause]) => ApiException(
        statusCode: 0,
        message: 'Không kết nối được tới server.\n'
            'Kiểm tra lại kết nối mạng rồi thử lại.',
        debugDetail: cause?.toString(),
      );

  /// Hết thời gian chờ — tách riêng để câu chữ sát với cảm nhận người dùng.
  factory ApiException.timeout(int seconds, [Object? cause]) => ApiException(
        statusCode: 0,
        message: 'Server phản hồi quá chậm (quá $seconds giây).\n'
            'Vui lòng thử lại.',
        debugDetail: cause?.toString(),
      );

  /// Server trả về body không phải JSON như mong đợi.
  factory ApiException.badFormat(int statusCode) => ApiException(
        statusCode: statusCode,
        message: 'Dữ liệu trả về từ server không đúng định dạng.',
        debugDetail: 'HTTP $statusCode, body khong phai JSON',
      );

  bool get isNetworkError => statusCode == 0;

  bool get isUnauthorized => statusCode == 401;

  bool get isNotFound => statusCode == 404;

  @override
  String toString() {
    final codePart = code == null ? '' : '/$code';
    final detailPart = debugDetail == null ? '' : ' | $debugDetail';
    return 'ApiException($statusCode$codePart): $message$detailPart';
  }
}
