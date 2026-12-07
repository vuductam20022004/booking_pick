import 'package:app_dat_san_master/app/routes/app_routes.dart';
import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:app_dat_san_master/features/social/data/social_api.dart';
import 'package:app_dat_san_master/features/social/presentation/direct_chat_screen.dart';
import 'package:app_dat_san_master/features/social/presentation/social_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SocialFixture extends SocialApi {
  SocialContact alice = const SocialContact(
    id: 2,
    name: 'An',
    state: ContactState.none,
  );
  SocialContact bob = const SocialContact(
    id: 3,
    name: 'Bình',
    state: ContactState.incoming,
  );
  final _thread = <DirectMessage>[];
  final attempts = <String>[];

  @override
  Future<List<SocialContact>> search(String name, int page) async => [
    if (name == 'An') alice,
  ];

  @override
  Future<List<SocialContact>> contacts(ContactState state, int page) async =>
      [alice, bob].where((contact) => contact.state == state).toList();

  @override
  Future<SocialContact> request(int peer) async {
    expect(peer, alice.id);
    return alice = SocialContact(
      id: alice.id,
      name: alice.name,
      state: ContactState.outgoing,
    );
  }

  @override
  Future<SocialContact> accept(int peer) async {
    expect(peer, bob.id);
    return bob = SocialContact(
      id: bob.id,
      name: bob.name,
      state: ContactState.friend,
    );
  }

  @override
  Future<List<DirectMessage>> messages(
    int peer, {
    int? after,
    int? before,
  }) async =>
      _thread
          .where(
            (message) =>
                (after == null || message.id > after) &&
                (before == null || message.id < before),
          )
          .toList();

  @override
  Future<DirectMessage> send(int peer, String clientId, String text) async {
    attempts.add(clientId);
    if (attempts.length == 1) {
      _thread.add(
        DirectMessage(
          id: 1,
          mine: true,
          body: text,
          sentAt: DateTime.utc(2030),
        ),
      );
      throw const ApiException(statusCode: 0, message: 'Mất kết nối');
    }
    return _thread.first;
  }

  void receive() => _thread.add(
    DirectMessage(
      id: 2,
      mine: false,
      body: 'Chào bạn 👋',
      sentAt: DateTime.utc(2030),
    ),
  );
}

void main() {
  testWidgets('the chat route opens the real friends inbox', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final context = tester.element(find.byType(Scaffold));
    expect(AppRoutes.routes[AppRoutes.chat]!(context), isA<SocialScreen>());
  });

  testWidgets('can search and invite, accept a request and open its chat', (
    tester,
  ) async {
    final api = _SocialFixture();
    await tester.pumpWidget(MaterialApp(home: SocialScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tìm bạn'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'An');
    await tester.tap(find.byTooltip('Tìm kiếm'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Gửi lời mời'));
    await tester.pumpAndSettle();
    expect(find.text('Đã gửi lời mời'), findsOneWidget);

    await tester.tap(find.text('Lời mời'));
    await tester.pumpAndSettle();
    expect(find.text('Bình'), findsOneWidget);
    await tester.tap(find.byTooltip('Chấp nhận'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có lời mời kết bạn.'), findsOneWidget);
    await tester.tap(find.text('Bạn bè'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Nhắn tin'));
    await tester.pumpAndSettle();
    expect(find.text('Hãy gửi lời chào đầu tiên.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('retry keeps the request ID and polling shows a reply', (
    tester,
  ) async {
    final api = _SocialFixture();
    await tester.pumpWidget(
      MaterialApp(
        home: DirectChatScreen(
          contact: const SocialContact(
            id: 3,
            name: 'Bình',
            state: ContactState.friend,
          ),
          api: api,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Xin chào');
    await tester.pump();
    await tester.tap(find.byTooltip('Gửi tin nhắn'));
    await tester.pumpAndSettle();
    expect(find.text('Mất kết nối'), findsOneWidget);
    expect(find.text('Xin chào'), findsOneWidget);

    await tester.tap(find.byTooltip('Gửi tin nhắn'));
    await tester.pumpAndSettle();
    expect(api.attempts, hasLength(2));
    expect(api.attempts.first, api.attempts.last);
    expect(find.text('Xin chào'), findsOneWidget);
    api.receive();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Chào bạn 👋'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
