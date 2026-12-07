import 'package:app_dat_san_master/features/community/data/community_api.dart';
import 'package:app_dat_san_master/features/community/presentation/booking_game_panel.dart';
import 'package:app_dat_san_master/features/community/presentation/community_screen.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_location_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CommunityFixture extends CommunityApi {
  final bool host;
  bool joined = false;
  CommunityGame? created;

  _CommunityFixture({this.host = false});

  CommunityGame get game => CommunityGame.fromJson({
    'id': 1,
    'courtName': 'Sân A',
    'address': '197 Trần Phú',
    'organizer': 'An',
    'date': '2030-12-04',
    'start': '18:00:00',
    'end': '19:00:00',
    'field': 'A1',
    'capacity': 1,
    'guestCount': joined ? 1 : 0,
    'note': 'Đánh đôi',
    'open': true,
    'closed': false,
    'host': host,
    'joined': joined,
  });

  @override
  Future<List<CommunityGame>> games({
    required bool mine,
    required int page,
  }) async => mine && !joined ? [] : [game];

  @override
  Future<CommunityGame> join(int id) async {
    joined = true;
    return game;
  }

  @override
  Future<CommunityGame> leave(int id) async {
    joined = false;
    return game;
  }

  @override
  Future<CommunityGame?> forSlot(int slot) async => created;

  @override
  Future<CommunityGame> create(int slot, int capacity, String note) async {
    expect(slot, 42);
    expect(capacity, 3);
    expect(note, 'Giao lưu');
    return created = game;
  }
}

void main() {
  test('Google Maps link preserves Vietnamese address and venue name', () {
    final uri = CourtLocationPanel.googleMapsUrl(
      'Sân A & B',
      '197 Trần Phú, Quận 5',
    );
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['query'], 'Sân A & B, 197 Trần Phú, Quận 5');
  });

  test('slot freshness uses Vietnam time', () {
    final now = DateTime.utc(2030, 12, 4, 11);
    expect(
      BookingGamePanel.isUpcoming('2030-12-04', '18:01:00', now: now),
      isTrue,
    );
    expect(
      BookingGamePanel.isUpcoming('2030-12-04', '18:00:00', now: now),
      isFalse,
    );
  });

  testWidgets('community can join, find its own game and leave', (
    tester,
  ) async {
    final api = _CommunityFixture();
    await tester.pumpWidget(MaterialApp(home: CommunityScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Còn 1 chỗ'), findsOneWidget);
    await tester.tap(find.text('Tham gia'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tham gia'), findsOneWidget);
    await tester.tap(find.text('Kèo của tôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rời kèo'));
    await tester.pumpAndSettle();
    expect(find.text('Đã tham gia'), findsNothing);
  });

  testWidgets('booking details can publish a game for the selected slot', (
    tester,
  ) async {
    final api = _CommunityFixture(host: true);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: BookingGamePanel(slotId: 42, api: api))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xé vé · Mở kèo khung giờ này'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '3');
    await tester.enterText(find.byType(TextField).last, 'Giao lưu');
    await tester.tap(find.text('Đăng kèo'));
    await tester.pumpAndSettle();
    expect(find.text('Đóng kèo'), findsOneWidget);
  });
}
