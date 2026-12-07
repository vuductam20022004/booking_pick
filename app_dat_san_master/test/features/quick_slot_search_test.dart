import 'dart:convert';

import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/booking_info_screen.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/slot_picker_screen.dart';
import 'package:app_dat_san_master/features/booking/presentation/widgets/slot_suggestions_sheet.dart';
import 'package:app_dat_san_master/features/profile/data/profile_repository.dart';
import 'package:app_dat_san_master/features/profile/presentation/providers/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object> _price(String field, String timeRange, int price) => {
  'nameField': field,
  'timeRange': timeRange,
  'price': price,
};

Map<String, String> _booked(DateTime date, String start, String end) => {
  'field_id': 'A1',
  'booking_date': DateFormat('yyyy-MM-dd').format(date),
  'time_start': start,
  'time_end': end,
};

DateTime get _today =>
    DateUtils.dateOnly(DateTime.now().toUtc().add(const Duration(hours: 7)));

Future<void> _openPicker(WidgetTester tester, ApiClient client) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create:
          (_) => UserProvider(
            profileRepository: ProfileRepository(apiClient: client),
          ),
      child: MaterialApp(
        home: SlotPickerScreen(
          id: 42,
          nameSan: 'Sân thử nhanh',
          diaChi: 'Quận 5',
          apiClient: client,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _chooseTomorrow(
  WidgetTester tester,
  DateTime today,
  DateTime tomorrow,
) async {
  await tester.tap(find.byIcon(Icons.calendar_today_outlined));
  await tester.pumpAndSettle();
  if (today.month != tomorrow.month) {
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(tomorrow.day.toString()).last);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _openSuggestions(WidgetTester tester) async {
  await tester.tap(find.text('Tìm giờ trống'));
  await tester.pumpAndSettle();
}

Finder get _sheet => find.byType(SlotSuggestionsSheet);
Finder get _results =>
    find.descendant(of: _sheet, matching: find.byType(ListTile));
Finder get _next => find.widgetWithText(FilledButton, 'Tiếp theo');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'filters, ranks, and opens a continuous range with refreshed prices',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final today = _today;
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      var pricesRead = 0;
      var occupancyReads = 0;
      final client = ApiClient(
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          switch (request.url.path) {
            case '/api/fields/42/prices':
              pricesRead++;
              return _json([
                _price('A1', '05:00-06:00', 90000),
                _price('A1', '06:00-07:00', 70000),
                _price('A1', '07:00-08:30', pricesRead < 3 ? 40000 : 50000),
                _price('A2', '05:00-08:30', 150000),
              ]);
            case '/api/bookings/booked-fields':
              expect(request.url.queryParameters['clubId'], '42');
              occupancyReads++;
              return _json([_booked(tomorrow, '06:05:00', '06:14:00')]);
            case '/api/users/profile':
              return _json({
                'id': 1,
                'fullName': 'Khách thử',
                'phone': '0900000000',
              });
            default:
              fail('Unexpected request ${request.url.path}');
          }
        }),
      );
      addTearDown(client.close);
      await _openPicker(tester, client);
      await _chooseTomorrow(tester, today, tomorrow);
      await _openSuggestions(tester);

      expect(
        tester.widget<ListTile>(_results.first).title,
        isA<Text>().having((text) => text.data, 'range', '05:00 – 06:00'),
      );
      expect(find.text('Sân A1 · 180.000 đ'), findsOneWidget);
      await tester.tap(find.text('90 phút'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('06:00').last);
      await tester.pumpAndSettle();

      expect(find.text('05:00 – 06:30'), findsNothing);
      expect(
        (tester.widget<ListTile>(_results.first).title as Text).data,
        '06:00 – 07:30',
      );
      expect(find.text('Sân A2 · 450.000 đ'), findsOneWidget);
      await tester.tap(find.text('Giá thấp nhất'));
      await tester.pumpAndSettle();

      expect(
        (tester.widget<ListTile>(_results.first).title as Text).data,
        '07:00 – 08:30',
      );
      expect(find.text('Sân A1 · 150.000 đ'), findsOneWidget);
      await tester.ensureVisible(find.text('06:30 – 08:00'));
      await tester.tap(find.text('06:30 – 08:00'));
      await tester.pumpAndSettle();

      final info = tester.widget<BookingInfoScreen>(
        find.byType(BookingInfoScreen),
      );
      expect(info.idSan, 42);
      expect(info.selectedDate, tomorrow);
      expect(
        info.selectedSlots.map((slot) => info.courts[slot.dx.toInt()]).toSet(),
        {'A1'},
      );
      expect(
        info.selectedSlots.map((slot) => info.timeSlots[slot.dy.toInt()]),
        ['06:30', '07:00', '07:30'],
      );
      expect(info.totalCost, 170000);
      expect(occupancyReads, 3);
    },
  );

  testWidgets(
    'retains manual picks on close and rejects a newly booked suggestion',
    (tester) async {
      final today = _today;
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      var occupancyReads = 0;
      final client = ApiClient(
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          if (request.url.path == '/api/fields/42/prices') {
            return _json([_price('A1', '06:00-08:00', 50000)]);
          }
          expect(request.url.path, '/api/bookings/booked-fields');
          occupancyReads++;
          return _json([
            if (occupancyReads >= 3) _booked(tomorrow, '06:15:00', '06:45:00'),
          ]);
        }),
      );
      addTearDown(client.close);
      await _openPicker(tester, client);
      await _chooseTomorrow(tester, today, tomorrow);

      DataRow row() =>
          tester.widget<DataTable>(find.byType(DataTable)).rows.first;
      await tester.tap(find.byWidget(row().cells[3].child)); // 06:00
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_next).onPressed, isNotNull);
      await _openSuggestions(tester);
      await tester.tap(find.byTooltip('Đóng'));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_next).onPressed, isNotNull);
      expect(occupancyReads, 2);

      await _openSuggestions(tester);
      await tester.tap(find.text('06:00 – 07:00'));
      await tester.pumpAndSettle();
      expect(find.byType(BookingInfoScreen), findsNothing);
      expect(
        find.text('Khung giờ vừa thay đổi. Hãy chọn giờ khác.'),
        findsOneWidget,
      );
      expect(row().cells[3].onTap, isNull);
      expect(row().cells[4].onTap, isNull);

      await _openSuggestions(tester);
      await tester.tap(find.text('120 phút'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa có giờ trống khớp'), findsOneWidget);
      expect(_results, findsNothing);
    },
  );
}
