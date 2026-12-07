import 'package:app_dat_san_master/features/booking/data/booking_repository.dart';
import 'package:app_dat_san_master/features/booking/data/models/recurring_booking.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/recurring_booking_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repository extends BookingRepository {
  _Repository({this.blocked = false});

  final bool blocked;
  WeeklyBookingRequest? quoted;
  int confirmations = 0;

  @override
  Future<RecurringBookingPreview> quoteRecurring(
    WeeklyBookingRequest request,
  ) async {
    quoted = request;
    return RecurringBookingPreview(
      request: request,
      timeEnd: '20:00',
      totalPrice: 200000,
      quoteCode: 'fixture',
      occurrences: const [
        PricedBookingDay('2027-03-03', 100000),
        PricedBookingDay('2027-03-10', 100000),
      ],
      conflicts: {if (blocked) '2027-03-10'},
    );
  }

  @override
  Future<RecurringBookingReceipt> submitRecurring(
    RecurringBookingPreview preview, {
    required String idempotencyKey,
  }) async {
    expect(idempotencyKey, isNotEmpty);
    confirmations++;
    return const RecurringBookingReceipt('fixture', [1, 2]);
  }
}

void main() {
  Future<void> open(WidgetTester tester, _Repository repository) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: RecurringBookingScreen(
          clubName: 'Cầu Giấy',
          repository: repository,
          request: const WeeklyBookingRequest(
            clubId: 1,
            fieldName: 'A1',
            firstDate: '2027-03-03',
            untilDate: '2027-03-10',
            timeStart: '19:00',
            durationMinutes: 60,
          ),
        ),
      ),
    );
  }

  testWidgets('cho phép xem giá rồi xác nhận chuỗi trên màn hình hẹp', (
    tester,
  ) async {
    final repository = _Repository();
    await open(tester, repository);
    await tester.tap(find.text('2 tháng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem lịch và báo giá'));
    await tester.pumpAndSettle();
    expect(repository.quoted?.untilDate, '2027-05-02');
    final confirm = find.text('Xác nhận cả chuỗi');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Đã đặt 2 buổi'), findsOneWidget);
    expect(repository.confirmations, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hiện ngày bận và giữ thao tác xác nhận ngoài lịch bận', (
    tester,
  ) async {
    final repository = _Repository(blocked: true);
    await open(tester, repository);
    await tester.tap(find.text('Xem lịch và báo giá'));
    await tester.pumpAndSettle();
    expect(find.text('10/03/2027'), findsOneWidget);
    expect(find.text('Đã bận'), findsOneWidget);
    expect(find.text('Xác nhận cả chuỗi'), findsNothing);
    expect(repository.confirmations, 0);
  });
}
