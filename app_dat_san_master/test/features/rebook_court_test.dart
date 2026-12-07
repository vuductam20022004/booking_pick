import 'dart:convert';

import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/features/booking/data/booking_history_repository.dart';
import 'package:app_dat_san_master/features/booking/presentation/providers/booking_history_provider.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/booking_history_screen.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/booking_info_screen.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/slot_picker_screen.dart';
import 'package:app_dat_san_master/features/profile/data/profile_repository.dart';
import 'package:app_dat_san_master/features/profile/presentation/providers/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object> _price(String field, int price) => {
  'nameField': field,
  'timeRange': '06:00-09:00',
  'price': price,
};

Widget _picker(ApiClient client) => SlotPickerScreen(
  id: 42,
  nameSan: 'Cơ sở kiểm thử',
  diaChi: 'Quận 5',
  preferredField: 'A2',
  apiClient: client,
);

Finder get _next => find.widgetWithText(FilledButton, 'Tiếp theo');

Future<void> _chooseDate(
  WidgetTester tester,
  DateTime from,
  DateTime to,
) async {
  await tester.tap(find.byIcon(Icons.calendar_today_outlined));
  await tester.pumpAndSettle();
  if (from.month != to.month) {
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(to.day.toString()).last);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('legacy history opens rebooking for the same club and field', (
    tester,
  ) async {
    final api = ApiClient(
      httpClient: MockClient((request) async {
        if (request.url.path == '/api/users/profile') {
          return _json({'id': 1, 'fullName': 'Khách thử'});
        }
        expect(request.url.path, '/api/bookings/booked-user');
        return _json([
          {
            'sanId': 42,
            'tenSan': 'Cơ sở kiểm thử',
            'diaChiSan': 'Quận 5',
            'fieldId': 'A2',
            'bookingDate': '2025-01-08',
            'timeStart': '18:00:00',
            'timeEnd': '19:00:00',
            'trangThaiCheckIn': null,
          },
        ]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create:
                (_) => UserProvider(
                  profileRepository: ProfileRepository(apiClient: api),
                ),
          ),
          ChangeNotifierProvider(
            create:
                (_) => BookingHistoryProvider(
                  repository: BookingHistoryRepository(apiClient: api),
                ),
          ),
        ],
        child: const MaterialApp(home: BookingHistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cơ sở kiểm thử'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Đặt lại sân'));
    await tester.tap(find.text('Đặt lại sân'));
    await tester.pumpAndSettle();

    final picker = tester.widget<SlotPickerScreen>(
      find.byType(SlotPickerScreen),
    );
    expect(picker.id, 42);
    expect(picker.preferredField, 'A2');
    expect(picker.nameSan, 'Cơ sở kiểm thử');
  });

  testWidgets('uses current price and occupancy and resets when date changes', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(
      DateTime.now().toUtc().add(const Duration(hours: 7)),
    );
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final later = DateTime(today.year, today.month, today.day + 2);
    final bookedDate = DateFormat('yyyy-MM-dd').format(tomorrow);
    var occupancyReads = 0;
    final api = ApiClient(
      httpClient: MockClient((request) async {
        expect(request.method, 'GET');
        if (request.url.path == '/api/fields/42/prices') {
          return _json([_price('A1', 64000), _price('A2', 78000)]);
        }
        if (request.url.path == '/api/users/profile') {
          return _json({
            'id': 1,
            'fullName': 'Khách thử',
            'phone': '0900000000',
          });
        }
        expect(request.url.path, '/api/bookings/booked-fields');
        expect(request.url.queryParameters['clubId'], '42');
        occupancyReads++;
        return _json([
          {
            'booking_date': bookedDate,
            'field_id': 'A2',
            'time_start': '06:30:00',
            'time_end': '07:00:00',
          },
        ]);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create:
            (_) => UserProvider(
              profileRepository: ProfileRepository(apiClient: api),
            ),
        child: MaterialApp(home: _picker(api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sân lần trước · A2'), findsOneWidget);
    expect(find.text(DateFormat('dd-MM-yyyy').format(today)), findsOneWidget);
    expect(tester.widget<FilledButton>(_next).onPressed, isNull);
    await _chooseDate(tester, today, tomorrow);

    DataRow firstRow() =>
        tester.widget<DataTable>(find.byType(DataTable)).rows.first;
    expect((firstRow().cells.first.child as Text).data, 'A2');
    expect(firstRow().cells[1].onTap, isNull); // 05:00, no price
    expect(firstRow().cells[4].onTap, isNull); // 06:30, booked
    await tester.tap(find.byWidget(firstRow().cells[3].child)); // 06:00
    await tester.pumpAndSettle();
    expect(find.textContaining('78.000'), findsOneWidget);

    await tester.tap(_next);
    await tester.pumpAndSettle();
    final info = tester.widget<BookingInfoScreen>(
      find.byType(BookingInfoScreen),
    );
    expect(info.idSan, 42);
    expect(info.selectedDate, tomorrow);
    expect(info.courts.first, 'A2');
    expect(info.selectedSlots, {const Offset(0, 2)});
    expect(info.totalCost, 78000);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await _chooseDate(tester, tomorrow, later);
    expect(tester.widget<FilledButton>(_next).onPressed, isNull);
    expect(firstRow().cells[4].onTap, isNotNull);
    expect(occupancyReads, 3);
  });

  testWidgets(
    'blocks picking during an error and offers other fields on retry',
    (tester) async {
      var busy = true;
      final api = ApiClient(
        httpClient: MockClient((request) async {
          expect(request.method, 'GET');
          if (request.url.path == '/api/fields/42/prices') {
            return _json(
              List.generate(9, (index) => _price('B${index + 1}', 70000)),
            );
          }
          expect(request.url.path, '/api/bookings/booked-fields');
          return busy
              ? _json({'message': 'Lịch sân tạm gián đoạn.'}, 503)
              : _json([]);
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(MaterialApp(home: _picker(api)));
      await tester.pumpAndSettle();
      expect(find.text('Lịch sân tạm gián đoạn.'), findsOneWidget);
      expect(find.byType(DataTable), findsNothing);

      busy = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sân A2 hiện chưa mở đặt.'), findsOneWidget);
      expect(
        tester.widget<DataTable>(find.byType(DataTable)).rows,
        hasLength(9),
      );
      expect(tester.widget<FilledButton>(_next).onPressed, isNull);
    },
  );

  testWidgets(
    'shows an empty state when the venue has no available price bands',
    (tester) async {
      final client = ApiClient(httpClient: MockClient((_) async => _json([])));
      addTearDown(client.close);
      await tester.pumpWidget(MaterialApp(home: _picker(client)));
      await tester.pumpAndSettle();
      expect(
        find.text('Cơ sở kiểm thử hiện chưa có khung giờ mở đặt.'),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(DataTable), findsNothing);
    },
  );
}
