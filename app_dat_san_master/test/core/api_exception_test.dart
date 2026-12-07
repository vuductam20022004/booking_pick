import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

/// Thông điệp lỗi là thứ NGƯỜI DÙNG đọc, nên phải khoá lại bằng test:
/// trước đây chi tiết kỹ thuật bị nối thẳng vào message và hiện nguyên văn
/// "TimeoutException after 0:00:15.000000: Future not completed" lên màn hình.
void main() {
  group('ApiException.network', () {
    test('thong diep sach, khong lo chi tiet ky thuat', () {
      final ex = ApiException.network(
        Exception('SocketException: Connection refused (OS Error: ...)'),
      );

      expect(ex.message, isNot(contains('SocketException')));
      expect(ex.message, isNot(contains('Exception')));
      expect(ex.message, contains('Không kết nối được tới server'));
    });

    test('van giu chi tiet ky thuat o debugDetail de ghi log', () {
      final ex = ApiException.network(Exception('SocketException'));

      expect(ex.debugDetail, contains('SocketException'));
      expect(ex.toString(), contains('SocketException'));
    });

    test('la loi mang', () {
      expect(ApiException.network().isNetworkError, isTrue);
      expect(ApiException.network().statusCode, 0);
    });
  });

  group('ApiException.timeout', () {
    test('noi ro so giay, khong lo TimeoutException', () {
      final ex = ApiException.timeout(15, Exception('TimeoutException after 0:00:15'));

      expect(ex.message, contains('15 giây'));
      expect(ex.message, isNot(contains('TimeoutException')));
      expect(ex.debugDetail, contains('TimeoutException'));
    });
  });

  group('Loi nghiep vu tu backend', () {
    test('giu nguyen message va code cua backend', () {
      // Backend tra: {"status":"error","code":"1001","message":"Email đã được sử dụng!"}
      const ex = ApiException(
        statusCode: 400,
        code: '1001',
        message: 'Email đã được sử dụng!',
      );

      expect(ex.message, 'Email đã được sử dụng!');
      expect(ex.code, '1001');
      expect(ex.isNetworkError, isFalse);
    });

    test('nhan dien 401 de app biet dang xuat', () {
      const ex = ApiException(statusCode: 401, message: 'Chưa xác thực');

      expect(ex.isUnauthorized, isTrue);
    });
  });
}
