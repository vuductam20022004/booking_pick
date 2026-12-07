import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:app_dat_san_master/features/court/data/court_price_repository.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_price_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Prices extends CourtPriceRepository {
  _Prices({this.fail = false});
  bool fail;
  final List<int> requested = [];

  @override
  Future<List<dynamic>> fetchPrices(int courtId) async {
    requested.add(courtId);
    if (fail) {
      throw const ApiException(statusCode: 503, message: 'Không kết nối được');
    }
    return [
      {'nameField': 'A1', 'timeRange': '18:00-23:00', 'price': 150000.00},
      {'nameField': 'A1', 'timeRange': '05:00-12:00', 'price': 120000.00},
      {'nameField': 'V1', 'timeRange': '12:00-18:00', 'price': 130000.00},
      {'nameField': 'V1', 'timeRange': '18:00-23:00', 'price': null},
    ];
  }
}

void main() {
  testWidgets('prices group by field and filter on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Prices();
    await tester.pumpWidget(
      MaterialApp(
        home: CourtPriceScreen(
          id: 9,
          courtName: 'Pickleball Cầu Giấy',
          repository: repository,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requested, [9]);
    expect(find.text('Pickleball Cầu Giấy'), findsOneWidget);
    expect(find.text('Đơn giá mỗi 30 phút'), findsOneWidget);
    expect(find.text('120.000 đ'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('05:00 – 12:00')).dy,
      lessThan(tester.getTopLeft(find.text('18:00 – 23:00')).dy),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'V1'));
    await tester.pumpAndSettle();
    expect(find.text('120.000 đ'), findsNothing);
    expect(find.text('130.000 đ'), findsOneWidget);
    expect(find.text('0 đ'), findsNothing);
    expect(repository.requested, [9]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pricing load error offers retry for the same venue', (
    tester,
  ) async {
    final repository = _Prices(fail: true);
    await tester.pumpWidget(
      MaterialApp(home: CourtPriceScreen(id: 17, repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Không kết nối được'), findsOneWidget);
    repository.fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(repository.requested, [17, 17]);
    expect(find.text('150.000 đ'), findsOneWidget);
  });
}
