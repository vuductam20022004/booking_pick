import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:app_dat_san_master/features/booking/data/booking_repository.dart';
import 'package:app_dat_san_master/features/booking/data/models/booking.dart';
import 'package:app_dat_san_master/features/booking/data/models/booking_services.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/payment_screen.dart';
import 'package:app_dat_san_master/features/court/data/court_addon_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'quantity updates server quote and a changed price requires confirmation again',
    (tester) async {
      final bookings = CheckoutFixture(changePriceOnFirstSubmit: true);
      await openCheckout(tester, bookings);
      await tester.tap(find.byTooltip('Thêm Nước suối'));
      await tester.pumpAndSettle();
      expect(find.text('112.000 đ'), findsOneWidget);

      await tester.tap(find.text('Xác nhận đặt sân'));
      await tester.pumpAndSettle();
      expect(bookings.submissions.single.expectedTotalPrice, 112000);
      expect(find.text('115.000 đ'), findsOneWidget);
      expect(find.text('Giá đã thay đổi'), findsOneWidget);

      await tester.tap(find.text('Xác nhận đặt sân'));
      await tester.pumpAndSettle();
      expect(bookings.submissions.last.expectedTotalPrice, 115000);
      expect(bookings.submissions.last.services.single.toJson(), {
        'serviceId': 21,
        'quantity': 1,
      });
      expect(find.text('Đặt sân thành công'), findsOneWidget);
    },
  );

  testWidgets(
    'a timeout retries the same service selection and idempotency key',
    (tester) async {
      final bookings = CheckoutFixture(timeoutOnFirstSubmit: true);
      await openCheckout(tester, bookings);
      await tester.tap(find.byTooltip('Thêm Nước suối'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận đặt sân'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<IconButton>(find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == 'Thêm Nước suối',
            ))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Thử gửi lại'));
      await tester.pumpAndSettle();
      expect(bookings.submissions, hasLength(2));
      expect(bookings.submissions.last, same(bookings.submissions.first));
      expect(bookings.keys.toSet(), hasLength(1));
    },
  );
}

Future<void> openCheckout(WidgetTester tester, CheckoutFixture bookings) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PaymentScreen(
        idSan: 3,
        selectedDate: DateTime(2027, 3, 1),
        selectedSlots: {Offset.zero},
        courts: const ['A1'],
        timeSlots: const ['09:00'],
        nameSan: 'Sân thử',
        diaChi: 'Hà Nội',
        phone: '0123456789',
        bookingRepository: bookings,
        addonRepository: MenuFixture(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class MenuFixture extends CourtAddonRepository {
  @override
  Future<List<CourtAddon>> menu(int clubId) async => const [
    CourtAddon(
      id: 21,
      name: 'Nước suối',
      category: 'DRINK',
      unit: 'chai',
      unitPrice: 12000,
    ),
  ];
}

class CheckoutFixture extends BookingRepository {
  CheckoutFixture({
    this.changePriceOnFirstSubmit = false,
    this.timeoutOnFirstSubmit = false,
  });

  final bool changePriceOnFirstSubmit;
  final bool timeoutOnFirstSubmit;
  final submissions = <Booking>[];
  final keys = <String>[];
  int _unitPrice = 12000;

  @override
  Future<BookingQuote> quote({
    required int clubId,
    required String bookingDate,
    required List<Map<String, dynamic>> details,
    List<AddonSelection> services = const [],
  }) async {
    final quantity = services.isEmpty ? 0 : services.single.quantity;
    final serviceTotal = quantity * _unitPrice;
    return BookingQuote(
      totalHour: 1,
      totalPrice: 100000 + serviceTotal,
      courtTotal: 100000,
      serviceTotal: serviceTotal,
      services: [
        if (quantity > 0)
          BookedAddon(
            name: 'Nước suối',
            unit: 'chai',
            quantity: quantity,
            unitPrice: _unitPrice,
            lineTotal: serviceTotal,
          ),
      ],
    );
  }

  @override
  Future<BookingReceipt> submitBooking(
    Booking booking, {
    required String idempotencyKey,
  }) async {
    submissions.add(booking);
    keys.add(idempotencyKey);
    if (submissions.length == 1 && changePriceOnFirstSubmit) {
      _unitPrice = 15000;
      throw const ApiException(
        statusCode: 409,
        message: 'Giá đã thay đổi',
        code: '1015',
      );
    }
    if (submissions.length == 1 && timeoutOnFirstSubmit) {
      throw ApiException.timeout(1);
    }
    return BookingReceipt(id: 41, totalPrice: booking.expectedTotalPrice!);
  }
}
