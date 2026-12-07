import 'dart:async';

import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:app_dat_san_master/core/services/location_service.dart';
import 'package:app_dat_san_master/features/booking/data/booking_history_repository.dart';
import 'package:app_dat_san_master/features/community/data/community_api.dart';
import 'package:app_dat_san_master/features/community/data/group_api.dart';
import 'package:app_dat_san_master/features/community/presentation/community_hub_screen.dart';
import 'package:app_dat_san_master/features/court/data/court_repository.dart';
import 'package:app_dat_san_master/features/court/presentation/providers/court_provider.dart';
import 'package:app_dat_san_master/features/home/presentation/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Groups extends GroupApi {
  bool joinedPublic = false;
  bool joinedPrivate = false;
  bool revoked = false;
  final attempts = <String>[];
  final messagesForGroup = <GroupMessage>[];

  CommunityGroup _group(int id) {
    final isPublic = id == 1;
    final joined = isPublic ? joinedPublic : joinedPrivate;
    return CommunityGroup(
      id: id,
      name: isPublic ? 'Hội Đánh Đôi' : 'Nhóm luyện tập',
      description: 'Sinh hoạt cuối tuần',
      region: 'Hà Nội',
      visibility:
          isPublic ? GroupVisibility.publicGroup : GroupVisibility.privateGroup,
      memberCount: joined ? 2 : 1,
      owner: false,
      joined: joined,
      invited: !isPublic && !joined,
      canJoin: isPublic && !joined,
    );
  }

  @override
  Future<List<CommunityGroup>> groups(
    GroupScope scope, {
    String query = '',
    int page = 0,
  }) async => switch (scope) {
    GroupScope.discover => [_group(1)],
    GroupScope.mine => [
      if (joinedPublic) _group(1),
      if (joinedPrivate) _group(2),
    ],
    GroupScope.invites => [if (!joinedPrivate) _group(2)],
  };

  @override
  Future<CommunityGroup> detail(int id) async => _group(id);

  @override
  Future<CommunityGroup> join(int id) async {
    expect(id, 1);
    joinedPublic = true;
    return _group(id);
  }

  @override
  Future<CommunityGroup> accept(int id) async {
    expect(id, 2);
    joinedPrivate = true;
    return _group(id);
  }

  @override
  Future<GroupMessagePage> messages(int id, {int? before, int? after}) async {
    if (revoked) {
      throw const ApiException(statusCode: 404, message: 'Không tìm thấy nhóm');
    }
    final result =
        messagesForGroup
            .where((msg) => after == null || msg.revision > after)
            .toList();
    return GroupMessagePage(result, messagesForGroup.length, false);
  }

  @override
  Future<GroupMessage> send(int id, String clientId, String body) async {
    attempts.add(clientId);
    if (messagesForGroup.isEmpty) {
      messagesForGroup.add(
        GroupMessage(
          id: 10,
          revision: 1,
          senderName: 'Minh Anh',
          mine: true,
          body: body,
          sentAt: DateTime.utc(2030, 12, 4),
          hidden: false,
        ),
      );
      throw const ApiException(statusCode: 0, message: 'Mất kết nối');
    }
    return messagesForGroup.single;
  }
}

class _Games extends CommunityApi {
  @override
  Future<List<CommunityGame>> availableGames() async => [];

  @override
  Future<List<CommunityGame>> games({
    required bool mine,
    required int page,
  }) async => [];
}

class _ModeratedRoom extends _Groups {
  _ModeratedRoom() {
    joinedPublic = true;
  }

  final older = Completer<GroupMessagePage>();

  GroupMessage sample(int id, int revision, {required String? body}) =>
      GroupMessage(
        id: id,
        revision: revision,
        senderName: 'Minh Anh',
        mine: false,
        body: body,
        sentAt: DateTime.utc(2030),
        hidden: body == null,
      );

  @override
  Future<GroupMessagePage> messages(int id, {int? before, int? after}) async {
    if (before != null) return older.future;
    if (after == null) {
      return GroupMessagePage([sample(2, 2, body: 'Tin mới')], 2, true);
    }
    return GroupMessagePage(
      [if (after < 3) sample(1, 3, body: null)],
      3,
      false,
    );
  }
}

class _Courts extends CourtRepository {
  (double, double)? nearbyPoint;

  @override
  Future<List<dynamic>> fetchCourtsNearby({
    required double lat,
    required double lng,
    double? banKinhKm,
  }) {
    nearbyPoint = (lat, lng);
    return fetchCourts();
  }

  @override
  Future<List<dynamic>> fetchCourts() async => [
    {'id': 1, 'nameSan': 'Sân D1', 'diaChi': 'Hà Nội', 'images': ''},
    {'id': 2, 'nameSan': 'Sân D2', 'diaChi': 'Hải Phòng', 'images': ''},
  ];
}

class _Location extends LocationService {
  int requests = 0;
  LocationResult result = const LocationResult.success(21.03, 105.79);

  @override
  Future<LocationResult> layViTri({bool dungCache = true}) async {
    requests++;
    return result;
  }
}

Map<String, dynamic> _booking(
  String name,
  String date,
  String start,
  int? state,
) => {
  'tenSan': name,
  'bookingDate': date,
  'timeStart': start,
  'timeEnd': '20:00:00',
  'trangThaiCheckIn': state,
};

class _Bookings extends BookingHistoryRepository {
  @override
  Future<List<dynamic>> fetchHistory() async => [
    _booking('Sân đặt tiếp theo', '2090-12-04', '18:00:00', 0),
  ];
}

void main() {
  testWidgets('a delayed history page cannot restore a hidden message', (
    tester,
  ) async {
    final api = _ModeratedRoom();
    await tester.pumpWidget(
      MaterialApp(home: CommunityHubScreen(groupApi: api, gameApi: _Games())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hội Đánh Đôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem tin cũ'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    api.older.complete(
      GroupMessagePage([api.sample(1, 1, body: 'Nội dung cần ẩn')], 2, false),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nội dung cần ẩn'), findsNothing);
    expect(find.text('Tin nhắn đã được ẩn'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('selects the next active booking in the venue timezone', () {
    final next = nextBooking([
      _booking('Xa hơn', '2030-12-05', '18:00', null),
      _booking('Đã từ chối', '2030-12-04', '18:01', -1),
      _booking('Gần nhất', '2030-12-04', '18:30:00', null),
      _booking('Đã bắt đầu', '2030-12-04', '18:00', 1),
    ], DateTime.utc(2030, 12, 4, 11));
    expect(next?['tenSan'], 'Gần nhất');
  });

  testWidgets('a public group can be joined and chat retry reuses its UUID', (
    tester,
  ) async {
    final api = _Groups();
    await tester.pumpWidget(
      MaterialApp(home: CommunityHubScreen(groupApi: api, gameApi: _Games())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nhóm luyện tập'), findsNothing);
    await tester.tap(find.text('Hội Đánh Đôi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tham gia'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hẹn cả nhóm cuối tuần 🏓');
    await tester.pump();
    await tester.tap(find.byTooltip('Gửi tin nhắn nhóm'));
    await tester.pumpAndSettle();
    expect(find.text('Mất kết nối'), findsOneWidget);
    await tester.tap(find.byTooltip('Gửi tin nhắn nhóm'));
    await tester.pumpAndSettle();
    expect(api.attempts, hasLength(2));
    expect(api.attempts.first, api.attempts.last);
    expect(find.text('Hẹn cả nhóm cuối tuần 🏓'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a private invitation opens chat and access loss clears the room',
    (tester) async {
      final api = _Groups();
      await tester.pumpWidget(
        MaterialApp(home: CommunityHubScreen(groupApi: api, gameApi: _Games())),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lời mời'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nhóm luyện tập'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Gửi tin nhắn nhóm'), findsNothing);
      await tester.tap(find.text('Chấp nhận lời mời'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Gửi tin nhắn nhóm'), findsOneWidget);
      api.revoked = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Gửi tin nhắn nhóm'), findsNothing);
      expect(
        find.text('Bạn hiện không có quyền vào phòng chat này.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('home shows an upcoming booking and searches courts by address', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final courts = _Courts();
    final location = _Location();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create:
            (_) => CourtProvider(repository: courts, locationService: location),
        child: MaterialApp(
          home: HomeScreen(
            courts: courts,
            history: _Bookings(),
            games: _Games(),
            groups: _Groups(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lịch sắp tới'), findsOneWidget);
    expect(find.text('Sân đặt tiếp theo'), findsOneWidget);
    final vn = find.byWidgetPredicate(
      (w) => w is Image && w.semanticLabel == 'Cờ Việt Nam',
    );
    final gb = find.byWidgetPredicate(
      (w) => w is Image && w.semanticLabel == 'Cờ Vương quốc Anh',
    );
    expect(vn, findsOneWidget);
    expect(gb, findsOneWidget);
    expect(tester.getCenter(gb).dx, greaterThan(tester.getCenter(vn).dx));
    await tester.enterText(find.byType(TextField), 'ha noi');
    await tester.tap(find.byTooltip('Tìm sân'));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả sân'), findsOneWidget);
    expect(find.text('Sân D1'), findsOneWidget);
    expect(find.text('Sân D2'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Bản đồ sân'));
    await tester.pumpAndSettle();
    expect(find.text('Pickleball'), findsOneWidget);
    expect(location.requests, 0);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sân gần tôi'));
    await tester.pumpAndSettle();
    expect(location.requests, 1);
    expect(courts.nearbyPoint, (21.03, 105.79));
    expect(
      find.text('Khoảng cách ước tính theo tọa độ danh mục'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    location.result = const LocationResult.failed(LocationFailure.denied);
    await tester.tap(find.byTooltip('Sân gần tôi'));
    await tester.pumpAndSettle();
    expect(location.requests, 2);
    expect(find.text(location.result.thongDiep), findsOneWidget);
    expect(find.text('Sân D1'), findsOneWidget);
  });
}
