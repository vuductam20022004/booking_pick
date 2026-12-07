import 'package:app_dat_san_master/app/theme/app_theme.dart';
import 'package:app_dat_san_master/shared/widgets/conversation_view.dart';
import 'package:app_dat_san_master/shared/widgets/message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'chat separates dates and keeps controls within a narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final input = TextEditingController();
      final scroll = ScrollController();
      addTearDown(input.dispose);
      addTearDown(scroll.dispose);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 18, 20);
      final yesterday = DateTime(now.year, now.month, now.day - 1, 20, 15);
      const reply = 'Mình sẽ có mặt sớm 15 phút, mọi người nhớ mang vợt nhé 🏓';
      var hidden = 0;
      var loadedOlder = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            appBar: AppBar(
              toolbarHeight: 64,
              title: const ConversationTitle(
                name: 'Pickleball giao lưu cuối tuần',
                subtitle: '6 thành viên',
                icon: Icons.groups_outlined,
              ),
            ),
            body: ConversationView(
              messages: [
                MessageBubble(body: reply, mine: true, sentAt: today),
                MessageBubble(
                  body: 'Chốt 19h ở sân A1 nhé!',
                  sender: 'Nguyễn Minh Anh',
                  mine: false,
                  sentAt: today,
                ),
                MessageBubble(
                  body: 'Mọi người rảnh ngày mai không?',
                  sender: 'Quốc Huy',
                  mine: false,
                  sentAt: yesterday,
                  onHide: () => hidden++,
                ),
              ],
              scrollController: scroll,
              composer: input,
              loaded: true,
              sending: false,
              loadingOlder: false,
              onSend: () {},
              onReload: () {},
              onLoadOlder: () => loadedOlder++,
              emptyMessage: 'Hãy gửi lời chào đầu tiên.',
              hintText: 'Nhập tin nhắn nhóm',
              sendTooltip: 'Gửi tin nhắn nhóm',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('6 thành viên'), findsOneWidget);
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(find.text('Hôm qua'), findsOneWidget);
      expect(find.text('18:20'), findsNWidgets(2));
      expect(find.text(reply), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Hôm qua')).dy,
        lessThan(tester.getTopLeft(find.text('Hôm nay')).dy),
      );
      await tester.tap(find.text('Xem tin cũ'));
      expect(loadedOlder, 1);

      await tester.tap(find.byTooltip('Thao tác tin nhắn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ẩn tin nhắn'));
      await tester.pumpAndSettle();
      expect(hidden, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('composer enables sending only for a draft and shows progress', (
    tester,
  ) async {
    final input = TextEditingController();
    final scroll = ScrollController();
    addTearDown(input.dispose);
    addTearDown(scroll.dispose);

    var sends = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder:
                (context, setState) => ConversationView(
                  messages: const [],
                  scrollController: scroll,
                  composer: input,
                  loaded: true,
                  sending: sends > 0,
                  loadingOlder: false,
                  onSend: () => setState(() => sends++),
                  onReload: () {},
                  emptyMessage: 'Hãy gửi lời chào đầu tiên.',
                  hintText: 'Nhập tin nhắn',
                  sendTooltip: 'Gửi tin nhắn',
                ),
          ),
        ),
      ),
    );

    final button = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Gửi tin nhắn',
    );
    expect(tester.widget<IconButton>(button).onPressed, isNull);
    final field = find.byType(TextField);
    await tester.enterText(field, '   ');
    await tester.pump();
    expect(tester.widget<IconButton>(button).onPressed, isNull);

    await tester.enterText(field, 'Chào bạn 🎾\nMình hẹn 18h.');
    await tester.pump();
    expect(tester.widget<IconButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pump();
    expect(sends, 1);
    expect(tester.widget<IconButton>(button).onPressed, isNull);
    expect(tester.widget<TextField>(field).readOnly, isTrue);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
