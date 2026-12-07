import 'package:app_dat_san_master/core/errors/api_exception.dart';
import 'package:app_dat_san_master/core/services/location_service.dart';
import 'package:app_dat_san_master/features/assistant/data/assistant_repository.dart';
import 'package:app_dat_san_master/features/assistant/data/models/assistant_models.dart';
import 'package:app_dat_san_master/features/assistant/presentation/providers/assistant_provider.dart';
import 'package:app_dat_san_master/features/booking/data/booking_repository.dart';
import 'package:app_dat_san_master/features/booking/data/models/booking.dart';
import 'package:app_dat_san_master/features/booking/data/models/recurring_booking.dart';
import 'package:flutter_test/flutter_test.dart';

/// Trợ lý trả lời theo kịch bản, không gọi mạng.
class _FakeAssistant implements AssistantRepository {
  _FakeAssistant(this.replies);

  final List<AssistantReply> replies;
  final List<List<ChatTurn>> historiesSent = [];
  Object? throwThis;

  @override
  Future<AssistantReply> send(
    String message, {
    List<ChatTurn> history = const [],
    LocationResult? location,
  }) async {
    historiesSent.add(history);
    if (throwThis != null) throw throwThis!;
    return replies.removeAt(0);
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBooking implements BookingRepository {
  int nextId = 9001;
  final List<String?> keysUsed = [];
  final List<Booking> created = [];
  final List<RecurringBookingPreview> recurring = [];
  bool shouldFail = false;

  @override
  Future<int> createBooking(Booking booking, {String? idempotencyKey}) async {
    keysUsed.add(idempotencyKey);
    if (shouldFail) return BookingRepository.failed;
    created.add(booking);
    return nextId++;
  }

  @override
  Future<RecurringBookingReceipt> submitRecurring(
    RecurringBookingPreview preview, {
    required String idempotencyKey,
  }) async {
    expect(idempotencyKey, isNotEmpty);
    recurring.add(preview);
    return const RecurringBookingReceipt('fixture-series', [9001, 9002]);
  }

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _proposalJson = {
  'clubId': 1,
  'clubName': 'San Pickleball Cau Giay',
  'bookingDate': '2026-10-28',
  'fieldName': 'A1',
  'totalHour': 1,
  'totalPrice': 300000,
  'items': [
    {
      'fieldId': 'A1',
      'timeStart': '19:00:00',
      'timeEnd': '19:30:00',
      'price': 150000,
    },
    {
      'fieldId': 'A1',
      'timeStart': '19:30:00',
      'timeEnd': '20:00:00',
      'price': 150000,
    },
  ],
};

AssistantReply _replyWithProposal() => AssistantReply(
  answer: 'Mình giữ tạm…',
  intent: 'booking',
  proposal: BookingProposal.tryParse(_proposalJson),
);

void main() {
  group('BookingProposal', () {
    test('đọc đúng từ JSON của AI service', () {
      final p = BookingProposal.tryParse(_proposalJson)!;
      expect(p.clubId, 1);
      expect(p.fieldName, 'A1');
      expect(p.timeRange, '19:00 - 20:00');
      expect(p.totalPrice, 300000);
    });

    test('đề nghị không có khung giờ nào thì bỏ, không dựng thẻ rỗng', () {
      expect(BookingProposal.tryParse({..._proposalJson, 'items': []}), isNull);
      expect(BookingProposal.tryParse(null), isNull);
    });

    test('toBooking giữ nguyên giá từ server, không tự cộng lại', () {
      final booking = BookingProposal.tryParse(_proposalJson)!.toBooking();
      final json = booking.toJson();

      expect(json['totalPrice'], 300000);
      expect(json['expectedTotalPrice'], 300000);
      expect(json['totalHour'], 1);
      expect(json['paymentMethod'], 'LATER');
      expect((json['details'] as List).length, 2);
      // userId đã bị bỏ khỏi body: server lấy danh tính từ JWT.
      expect(json.containsKey('userId'), isFalse);
    });
  });

  group('AssistantProvider', () {
    test('xác nhận thẻ định kỳ gửi đúng một yêu cầu tạo chuỗi', () async {
      final bookings = _FakeBooking();
      final proposal =
          BookingProposal.tryParse({
            'clubId': 1,
            'clubName': 'Sân Cầu Giấy',
            'fieldName': 'A1',
            'bookingDate': '2026-12-09',
            'totalPrice': 600000,
            'recurring': {
              'clubId': 1,
              'fieldName': 'A1',
              'firstDate': '2026-12-09',
              'untilDate': '2026-12-16',
              'timeStart': '19:00',
              'timeEnd': '20:00',
              'durationMinutes': 60,
              'totalPrice': 600000,
              'quoteCode': 'fixture',
              'conflicts': <String>[],
              'occurrences': [
                {'date': '2026-12-09', 'totalPrice': 300000},
                {'date': '2026-12-16', 'totalPrice': 300000},
              ],
            },
          })!;
      final provider = AssistantProvider(
        assistant: _FakeAssistant([]),
        booking: bookings,
      );
      addTearDown(provider.dispose);
      expect(proposal.timeRange, '19:00 - 20:00');
      expect(await provider.confirm(proposal), 9001);
      expect(await provider.confirm(proposal), isNull);
      expect(bookings.recurring, hasLength(1));
      expect(bookings.created, isEmpty);
      expect(provider.turns.last.content, contains('Đã đặt 2 buổi'));
    });

    test('gửi tin nhắn thì thêm lượt người dùng rồi lượt trả lời', () async {
      final assistant = _FakeAssistant([
        const AssistantReply(answer: 'Chào bạn nhé', intent: 'faq'),
      ]);
      final provider = AssistantProvider(
        assistant: assistant,
        booking: _FakeBooking(),
      );

      await provider.send('xin chào');

      expect(provider.turns.length, 3); // lời chào + hỏi + đáp
      expect(provider.turns[1].isUser, isTrue);
      expect(provider.turns[2].content, 'Chào bạn nhé');
      expect(provider.turns.any((t) => t.isPending), isFalse);
    });

    test('lịch sử gửi lên KHÔNG chứa lượt đang chờ', () async {
      final assistant = _FakeAssistant([
        const AssistantReply(answer: 'a', intent: 'faq'),
        const AssistantReply(answer: 'b', intent: 'faq'),
      ]);
      final provider = AssistantProvider(
        assistant: assistant,
        booking: _FakeBooking(),
      );

      await provider.send('câu 1');
      await provider.send('câu 2');

      expect(assistant.historiesSent.last.any((t) => t.isPending), isFalse);
    });

    test(
      'lỗi mạng hiện câu dành cho người dùng, không lộ chi tiết kỹ thuật',
      () async {
        final assistant = _FakeAssistant([])
          ..throwThis = ApiException.timeout(60, Exception('TimeoutException'));
        final provider = AssistantProvider(
          assistant: assistant,
          booking: _FakeBooking(),
        );

        await provider.send('xin chào');

        final answer = provider.turns.last.content;
        expect(answer, isNotEmpty);
        expect(answer.contains('TimeoutException'), isFalse);
      },
    );

    test(
      'bấm xác nhận mới tạo đơn — trả lời có đề nghị thì chưa đặt gì',
      () async {
        final booking = _FakeBooking();
        final provider = AssistantProvider(
          assistant: _FakeAssistant([_replyWithProposal()]),
          booking: booking,
        );

        await provider.send('đặt sân cầu giấy mai 7h tối');

        expect(provider.turns.last.proposal, isNotNull);
        expect(booking.created, isEmpty); // <- ranh giới an toàn
      },
    );

    test('xác nhận tạo đúng một đơn và khoá thẻ lại', () async {
      final booking = _FakeBooking();
      final provider = AssistantProvider(
        assistant: _FakeAssistant([_replyWithProposal()]),
        booking: booking,
      );
      await provider.send('đặt sân');
      final proposal = provider.turns.last.proposal!;

      final id = await provider.confirm(proposal);

      expect(id, 9001);
      expect(booking.created.length, 1);
      expect(provider.bookingIdOf(proposal), 9001);
      expect(provider.turns.last.content, contains('#9001'));
    });

    test('bấm xác nhận lần hai KHÔNG tạo thêm đơn', () async {
      final booking = _FakeBooking();
      final provider = AssistantProvider(
        assistant: _FakeAssistant([_replyWithProposal()]),
        booking: booking,
      );
      await provider.send('đặt sân');
      final proposal = provider.turns.last.proposal!;

      await provider.confirm(proposal);
      final second = await provider.confirm(proposal);

      expect(second, isNull);
      expect(booking.created.length, 1);
    });

    test(
      'mỗi đề nghị có một khoá chống trùng riêng, giữ nguyên khi thử lại',
      () async {
        final booking = _FakeBooking()..shouldFail = true;
        final provider = AssistantProvider(
          assistant: _FakeAssistant([_replyWithProposal()]),
          booking: booking,
        );
        await provider.send('đặt sân');
        final proposal = provider.turns.last.proposal!;

        await provider.confirm(proposal); // thất bại
        booking.shouldFail = false;
        await provider.confirm(proposal); // thử lại

        expect(booking.keysUsed.length, 2);
        // Cùng một khoá -> server trả lại đơn cũ thay vì tạo đơn thứ hai.
        expect(booking.keysUsed[0], booking.keysUsed[1]);
        expect(booking.keysUsed[0], isNotNull);
      },
    );

    test(
      'đặt thất bại thì báo và KHÔNG khoá thẻ, để người dùng thử lại',
      () async {
        final booking = _FakeBooking()..shouldFail = true;
        final provider = AssistantProvider(
          assistant: _FakeAssistant([_replyWithProposal()]),
          booking: booking,
        );
        await provider.send('đặt sân');
        final proposal = provider.turns.last.proposal!;

        final id = await provider.confirm(proposal);

        expect(id, isNull);
        expect(provider.bookingIdOf(proposal), isNull);
        expect(provider.turns.last.content, contains('chưa đặt được'));
      },
    );

    test('xoá hội thoại giữ lại lời chào và quên các đề nghị cũ', () async {
      final provider = AssistantProvider(
        assistant: _FakeAssistant([_replyWithProposal()]),
        booking: _FakeBooking(),
      );
      await provider.send('đặt sân');

      provider.clear();

      expect(provider.turns.length, 1);
      expect(provider.turns.first.isUser, isFalse);
    });
  });
}
