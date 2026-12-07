import 'dart:convert';
import 'dart:typed_data';

import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/core/services/location_service.dart';
import 'package:app_dat_san_master/features/assistant/data/assistant_repository.dart';
import 'package:app_dat_san_master/features/assistant/data/models/assistant_models.dart';
import 'package:app_dat_san_master/features/assistant/data/models/voice_reply.dart';
import 'package:app_dat_san_master/features/assistant/data/voice_media.dart';
import 'package:app_dat_san_master/features/assistant/presentation/providers/assistant_provider.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/assistant_fab.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/assistant_panel.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/booking_proposal_card.dart';
import 'package:app_dat_san_master/features/booking/data/booking_repository.dart';
import 'package:app_dat_san_master/features/booking/data/models/booking.dart';
import 'package:app_dat_san_master/shared/widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const proposal = BookingProposal(
  clubId: 7,
  clubName: 'Sân thử',
  bookingDate: '2027-03-01',
  fieldName: 'A1',
  items: [
    ProposalItem(
      fieldId: 'A1',
      timeStart: '09:00',
      timeEnd: '09:30',
      price: 90000,
    ),
  ],
  totalHour: 1,
  totalPrice: 90000,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final audio = Uint8List.fromList([1, 2, 3]);

  setUp(() {
    SharedPreferences.setMockInitialValues({'auth_token': 'fixture-jwt'});
  });

  test(
    'normal chat and voice serialize the same opt-in location object',
    () async {
      final paths = <String>[];
      final repository = AssistantRepository(
        apiClient: ApiClient(
          baseUrl: 'http://fixture.test',
          httpClient: MockClient((request) async {
            paths.add(request.url.path);
            expect(jsonDecode(request.body)['location'], {
              'lat': 21.03,
              'lng': 105.79,
            });
            const reply = {
              'answer': 'Tìm được sân gần bạn',
              'intent': 'advisory',
            };
            final body =
                request.url.path == '/chat'
                    ? reply
                    : {'transcript': 'Tìm sân gần tôi', 'reply': reply};
            return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
          }),
        ),
      );
      const location = LocationResult.success(21.03, 105.79);
      await repository.send('Tìm sân gần tôi', location: location);
      await repository.sendVoice(audio, location: location);
      expect(paths, ['/chat', '/voice/chat']);
    },
  );

  test(
    'voice API uses the chat token, filtered history and WAV payload',
    () async {
      final repository = AssistantRepository(
        apiClient: ApiClient(
          baseUrl: 'http://fixture.test',
          httpClient: MockClient((request) async {
            expect(request.url.path, '/voice/chat');
            expect(request.headers['authorization'], 'Bearer fixture-jwt');
            expect(jsonDecode(request.body), {
              'audio_format': 'wav',
              'audio_base64': 'AQID',
              'history': [
                {'role': 'user', 'content': 'Tin nhắn trước'},
              ],
              'speak': true,
              'pending_confirmation_id': 'test-id',
            });
            return http.Response.bytes(
              utf8.encode(
                jsonEncode({
                  'transcript': 'Xác nhận đặt sân',
                  'reply': {'answer': 'Đã nhận yêu cầu', 'intent': 'booking'},
                  'audio_status': 'ok',
                  'audio': {'format': 'wav', 'data': 'AQID'},
                  'confirmation': {'id': 'test-id', 'decision': 'accepted'},
                }),
              ),
              200,
            );
          }),
        ),
      );

      final result = await repository.sendVoice(
        audio,
        history: const [
          ChatTurn(role: 'user', content: 'Tin nhắn trước'),
          ChatTurn(role: 'assistant', content: '', isPending: true),
        ],
        pendingConfirmationId: 'test-id',
        location: const LocationResult.success(21.03, 105.79),
      );
      expect(result.transcript, 'Xác nhận đặt sân');
      expect(result.wav, audio);
      expect(result.confirmationId, 'test-id');
    },
  );

  testWidgets(
    'nearby asks for GPS and shares it with text and voice until switched off',
    (tester) async {
      final repository = _VoiceRepository();
      final provider = AssistantProvider(assistant: repository);
      addTearDown(provider.dispose);
      final locationService = _LocationFixture();
      await _openPanel(
        tester,
        provider,
        _VoiceMedia(audio),
        locationService: locationService,
      );
      expect(locationService.calls, 0);
      await tester.tap(find.widgetWithText(ActionChip, 'Sân gần tôi'));
      await tester.pumpAndSettle();
      expect(locationService.calls, 1);
      expect(repository.textLocation?.latitude, 21.03);
      expect(repository.textLocation?.longitude, 105.79);

      await tester.tap(find.byTooltip('Ghi âm'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Dừng và gửi bản ghi'));
      await tester.pumpAndSettle();
      expect(repository.voiceLocation?.longitude, 105.79);

      await tester.tap(
        find.widgetWithText(FilterChip, 'Chia sẻ vị trí trong chat này'),
      );
      await tester.enterText(find.byType(TextField), 'Tìm sân ở Cầu Giấy');
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(repository.textLocation, isNull);
    },
  );

  testWidgets(
    'proposal displays club photo, address, exact duration and quoted total on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final provider = AssistantProvider(assistant: _VoiceRepository());
      addTearDown(provider.dispose);
      final withPhoto =
          BookingProposal.tryParse({
            'clubId': 7,
            'clubName': 'Sân thử',
            'bookingDate': '2027-03-01',
            'fieldName': 'A1',
            'totalHour': 1,
            'totalPrice': 90000,
            'items': [
              {
                'fieldId': 'A1',
                'timeStart': '09:00',
                'timeEnd': '09:30',
                'price': 90000,
              },
            ],
            'court': {
              'address': 'Cầu Giấy, Hà Nội',
              'imageUrl': 'https://fixture.test/court.jpg',
            },
          })!;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: BookingProposalCard(proposal: withPhoto),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppNetworkImage>(find.byType(AppNetworkImage)).url,
        withPhoto.court!.imageUrl,
      );
      expect(find.text('Cầu Giấy, Hà Nội'), findsOneWidget);
      expect(find.text('09:00 - 09:30 · 30 phút'), findsOneWidget);
      expect(find.text('90.000 đ'), findsOneWidget);
      expect(find.text('Xác nhận đặt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'chat mic records, sends a turn, shows text and plays the reply',
    (tester) async {
      final repository = _VoiceRepository();
      final media = _VoiceMedia(audio);
      final provider = AssistantProvider(assistant: repository);
      await _openPanel(tester, provider, media);

      await tester.tap(find.byTooltip('Ghi âm'));
      await tester.pumpAndSettle();
      expect(find.text('Đang ghi âm · Bấm nút dừng để gửi'), findsOneWidget);
      await tester.tap(find.byTooltip('Dừng và gửi bản ghi'));
      await tester.pumpAndSettle();

      expect(repository.pendingId, isNull);
      expect(repository.sentHistory.single.role, 'assistant');
      expect(find.text('Sân mở cửa mấy giờ?'), findsOneWidget);
      expect(find.text('Sân mở cửa lúc sáu giờ.'), findsOneWidget);
      expect(media.played, audio);
      expect(find.byTooltip('Ghi âm'), findsOneWidget);
    },
  );

  testWidgets('a denied microphone permission leaves text chat available', (
    tester,
  ) async {
    final repository = _VoiceRepository();
    final media = _VoiceMedia(audio, permitted: false);
    await _openPanel(tester, AssistantProvider(assistant: repository), media);

    await tester.tap(find.byTooltip('Ghi âm'));
    await tester.pumpAndSettle();

    expect(find.text('Bạn cần cấp quyền micro để ghi âm.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    expect(repository.sentHistory, isEmpty);
  });

  test(
    'a stale confirmation cannot book and a matching one uses Java checkout once',
    () async {
      final repository = _VoiceRepository(matching: false);
      final bookings = _BookingFixture();
      final provider = AssistantProvider(
        assistant: repository,
        booking: bookings,
      );
      await provider.send('Đặt sân ngày mai');

      await provider.sendVoice(
        audio,
        proposal: proposal,
        panelIsActive: () => true,
      );
      expect(repository.pendingId, isNotNull);
      expect(bookings.calls, 0);

      repository.matching = true;
      await provider.sendVoice(
        audio,
        proposal: proposal,
        panelIsActive: () => true,
      );
      expect(
        repository.sentHistory.any(
          (turn) => turn.content == 'Đặt sân ngày mai',
        ),
        isTrue,
      );
      expect(bookings.calls, 1);
      expect(provider.bookingIdOf(proposal), 51);
      expect(provider.turns.last.paymentChoices.single.bookingId, 51);
      await provider.sendVoice(
        audio,
        proposal: proposal,
        panelIsActive: () => true,
      );
      expect(bookings.calls, 1);
    },
  );

  testWidgets(
    'assistant launcher opens the new chat and a prompt prepares a draft',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final provider = AssistantProvider(assistant: _VoiceRepository());
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(
            home: Scaffold(floatingActionButton: AssistantFab()),
          ),
        ),
      );
      await tester.tap(find.byType(AssistantFab));
      await tester.pumpAndSettle();
      expect(find.text('Bạn muốn chơi lúc nào?'), findsOneWidget);
      expect(find.byTooltip('Ghi âm'), findsOneWidget);
      final prices = find.widgetWithText(ActionChip, 'Hỏi giá sân');
      await tester.ensureVisible(prices);
      await tester.pumpAndSettle();
      await tester.tap(prices);
      await tester.pump();
      final input = tester.widget<TextField>(find.byType(TextField));
      expect(input.controller?.text, 'Cho tôi xem bảng giá sân ');
      expect(input.focusNode?.hasFocus, isTrue);
      expect(provider.turns, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  test('closing the panel during recognition prevents a booking', () async {
    var open = true;
    final repository = _VoiceRepository(onVoice: () => open = false);
    final bookings = _BookingFixture();
    final provider = AssistantProvider(
      assistant: repository,
      booking: bookings,
    );
    await provider.send('Đặt sân ngày mai');

    await provider.sendVoice(
      audio,
      proposal: proposal,
      panelIsActive: () => open,
    );

    expect(bookings.calls, 0);
    expect(provider.bookingIdOf(proposal), isNull);
  });
}

Future<void> _openPanel(
  WidgetTester tester,
  AssistantProvider provider,
  VoiceMedia media, {
  LocationService? locationService,
}) => tester.pumpWidget(
  ChangeNotifierProvider.value(
    value: provider,
    child: MaterialApp(
      home: Scaffold(
        body: AssistantPanel(
          voiceMedia: media,
          locationService: locationService,
        ),
      ),
    ),
  ),
);

class _LocationFixture extends LocationService {
  int calls = 0;

  @override
  Future<LocationResult> layViTri({bool dungCache = true}) async {
    calls++;
    return const LocationResult.success(21.03, 105.79);
  }
}

class _VoiceMedia extends VoiceMedia {
  _VoiceMedia(this.audio, {this.permitted = true});

  final Uint8List audio;
  final bool permitted;
  Uint8List? played;

  @override
  Future<bool> start() async => permitted;

  @override
  Future<Uint8List?> finish() async => audio;

  @override
  Future<void> play(Uint8List wav) async {
    played = wav;
  }
}

class _VoiceRepository extends AssistantRepository {
  _VoiceRepository({this.matching = true, this.onVoice});

  bool matching;
  final VoidCallback? onVoice;
  List<ChatTurn> sentHistory = [];
  String? pendingId;
  LocationResult? textLocation, voiceLocation;

  @override
  Future<AssistantReply> send(
    String message, {
    List<ChatTurn> history = const [],
    LocationResult? location,
  }) async {
    textLocation = location;
    return const AssistantReply(
      answer: 'Đây là đề xuất.',
      intent: 'booking',
      proposal: proposal,
    );
  }

  @override
  Future<VoiceReply> sendVoice(
    Uint8List wav, {
    List<ChatTurn> history = const [],
    String? pendingConfirmationId,
    LocationResult? location,
  }) async {
    voiceLocation = location;
    sentHistory = history;
    pendingId = pendingConfirmationId;
    onVoice?.call();
    return VoiceReply(
      transcript:
          pendingId == null ? 'Sân mở cửa mấy giờ?' : 'Xác nhận đặt sân',
      reply: const AssistantReply(
        answer: 'Sân mở cửa lúc sáu giờ.',
        intent: 'faq',
      ),
      wav: wav,
      confirmationId: matching ? pendingId : 'stale',
      decision: pendingId == null ? null : 'accepted',
    );
  }
}

class _BookingFixture extends BookingRepository {
  int calls = 0;

  @override
  Future<int> createBooking(Booking booking, {String? idempotencyKey}) async {
    calls++;
    expect(idempotencyKey, isNotEmpty);
    return 51;
  }
}
