import 'package:app_dat_san_master/shared/widgets/app_network_image.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Test cho các widget trạng thái dùng chung.
///
/// Đây là thứ người dùng nhìn thấy khi mạng hỏng hoặc chưa có dữ liệu, nên
/// đáng được khoá lại bằng test. (File `test/widget_test.dart` mặc định của
/// dự án vốn RỖNG 0 byte, làm `flutter test` hỏng ngay ở bước nạp — đã xoá.)
void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('AppErrorView', () {
    testWidgets('hien thong diep va nut Thu lai', (tester) async {
      var retried = 0;
      await tester.pumpWidget(wrap(
        AppErrorView(message: 'Mất kết nối', onRetry: () => retried++),
      ));

      expect(find.text('Mất kết nối'), findsOneWidget);
      expect(find.text('Thử lại'), findsOneWidget);

      await tester.tap(find.text('Thử lại'));
      expect(retried, 1);
    });

    testWidgets('khong hien nut Thu lai neu khong truyen onRetry', (tester) async {
      await tester.pumpWidget(wrap(const AppErrorView(message: 'Lỗi')));

      expect(find.text('Lỗi'), findsOneWidget);
      expect(find.text('Thử lại'), findsNothing);
    });
  });

  group('AppEmptyView', () {
    testWidgets('hien thong diep rong va icon tuy chon', (tester) async {
      await tester.pumpWidget(wrap(
        const AppEmptyView(
          message: 'Bạn chưa đặt sân nào.',
          icon: Icons.event_busy,
        ),
      ));

      expect(find.text('Bạn chưa đặt sân nào.'), findsOneWidget);
      expect(find.byIcon(Icons.event_busy), findsOneWidget);
    });

    testWidgets('hien nut hanh dong khi duoc truyen', (tester) async {
      var tapped = false;
      await tester.pumpWidget(wrap(
        AppEmptyView(
          message: 'Trống',
          actionLabel: 'Đặt sân ngay',
          onAction: () => tapped = true,
        ),
      ));

      await tester.tap(find.text('Đặt sân ngay'));
      expect(tapped, isTrue);
    });
  });

  group('AppNetworkImage', () {
    testWidgets('url rong thi hien icon thay the, khong crash', (tester) async {
      await tester.pumpWidget(wrap(
        const AppNetworkImage(url: '', height: 100, width: 100),
      ));

      // Code cũ dùng NetworkImage(url) với url null/rỗng -> lỗi ngay khi build.
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.sports_tennis), findsOneWidget);
    });

    testWidgets('url null thi hien icon thay the', (tester) async {
      await tester.pumpWidget(wrap(
        const AppNetworkImage(url: null, height: 100, width: 100),
      ));

      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.sports_tennis), findsOneWidget);
    });
  });
}
