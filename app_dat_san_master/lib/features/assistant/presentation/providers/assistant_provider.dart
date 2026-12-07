import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../booking/data/booking_repository.dart';
import '../../data/assistant_repository.dart';
import '../../data/models/assistant_models.dart';
import '../../data/models/voice_reply.dart';

/// State của khung chat trợ lý.
///
/// Giữ luôn cả hội thoại ở đây (không ở widget) để người dùng đóng khung chat
/// rồi mở lại vẫn thấy đoạn đang nói dở.
class AssistantProvider extends ChangeNotifier {
  AssistantProvider({
    AssistantRepository? assistant,
    BookingRepository? booking,
  }) : _assistant = assistant ?? AssistantRepository(),
       _booking = booking ?? BookingRepository();

  final AssistantRepository _assistant;
  final BookingRepository _booking;

  final List<ChatTurn> _turns = [
    const ChatTurn(
      role: 'assistant',
      content:
          'Chào bạn! Mình có thể tư vấn sân, giải đáp thắc mắc và đặt sân '
          'giúp bạn. Bạn cần gì nào?',
    ),
  ];

  List<ChatTurn> get turns => List.unmodifiable(_turns);

  bool _isSending = false;
  bool get isSending => _isSending;
  int _generation = 0;
  final String _sessionId = const Uuid().v4();
  final Set<BookingProposal> _declined = {};

  /// Các đề nghị đã đặt thành công, khoá theo [_proposalKey]. Dùng để khoá thẻ
  /// xác nhận lại sau khi đặt xong — nếu không thì người dùng cuộn lên bấm lại
  /// thẻ cũ và tạo thêm một đơn nữa.
  final Map<String, int> _confirmedBookingIds = {};

  /// Khoá chống trùng, sinh MỘT LẦN cho mỗi đề nghị. Bấm lại vì mất mạng thì
  /// vẫn là cùng khoá, nên server trả lại đúng đơn cũ thay vì tạo đơn thứ hai.
  final Map<String, String> _idempotencyKeys = {};

  String? _confirming;
  bool get hasConfirmationInProgress => _confirming != null;
  bool isConfirming(BookingProposal proposal) =>
      _confirming == _proposalKey(proposal);
  bool isDeclined(BookingProposal proposal) => _declined.contains(proposal);

  int? bookingIdOf(BookingProposal proposal) =>
      _confirmedBookingIds[_proposalKey(proposal)];

  // ------------------------------------------------------------------ chat

  Future<void> send(String text, {LocationResult? location}) async {
    final message = text.trim();
    if (message.isEmpty || _isSending) return;

    final history = List<ChatTurn>.from(_turns);
    final generation = _generation;

    _turns.add(ChatTurn(role: 'user', content: message));
    _turns.add(const ChatTurn(role: 'assistant', content: '', isPending: true));
    _isSending = true;
    notifyListeners();

    ChatTurn? reply;
    final streamedText = StringBuffer();
    try {
      await for (final event in _assistant.sendStream(
        message,
        history: history,
        location: location,
        sessionId: _sessionId,
      )) {
        if (generation != _generation) return;
        if (event.tokenText != null) {
          streamedText.write(event.tokenText);
          _turns[_turns.length - 1] = ChatTurn(
            role: 'assistant',
            content: streamedText.toString(),
          );
          notifyListeners();
        } else if (event.reply != null) {
          final result = event.reply!;
          reply = ChatTurn(
            role: 'assistant',
            content: result.answer,
            proposal: result.proposal,
            sources: result.sources,
            communityGames: result.communityGames,
            payment: result.payment,
          );
        }
      }
      reply ??= ChatTurn(
        role: 'assistant',
        content: streamedText.isNotEmpty
            ? streamedText.toString()
            : 'Mình chưa nhận được phản hồi đầy đủ. Bạn thử lại nhé.',
      );
    } on ApiException catch (e) {
      // `message` của ApiException là câu dành cho người dùng; phần kỹ thuật
      // nằm ở `debugDetail` và không hiện ra đây.
      reply = ChatTurn(role: 'assistant', content: e.message);
    } catch (_) {
      reply = const ChatTurn(
        role: 'assistant',
        content:
            'Mình chưa kết nối được với trợ lý. Bạn thử lại sau ít phút nhé.',
      );
    }

    if (generation != _generation) return;
    _turns
      ..removeLast()
      ..add(reply);
    _isSending = false;
    notifyListeners();
  }

  Future<VoiceReply?> sendVoice(
    Uint8List wav, {
    BookingProposal? proposal,
    LocationResult? location,
    required bool Function() panelIsActive,
  }) async {
    if (_isSending || hasConfirmationInProgress) return null;
    if (proposal != null && !_canConfirmVoice(proposal)) return null;

    final confirmationId = proposal == null ? null : const Uuid().v4();
    final history = List<ChatTurn>.from(_turns);
    final generation = _generation;
    const pending = ChatTurn(role: 'assistant', content: '', isPending: true);
    _turns.add(pending);
    _isSending = true;
    notifyListeners();

    try {
      final token = await TokenStorage.read();
      if (token == null || token.isEmpty) {
        throw const ApiException(
          statusCode: 401,
          message: 'Bạn cần đăng nhập để trò chuyện bằng giọng nói.',
        );
      }
      if (generation != _generation || !panelIsActive()) return null;
      final voice = await _assistant.sendVoice(
        wav,
        history: history,
        pendingConfirmationId: confirmationId,
        location: location,
      );
      final currentToken = await TokenStorage.read();
      if (generation != _generation || token != currentToken) return null;
      _turns.remove(pending);
      _turns.addAll([
        ChatTurn(role: 'user', content: voice.transcript),
        ChatTurn(
          role: 'assistant',
          content: voice.reply.answer,
          proposal: voice.reply.proposal,
          sources: voice.reply.sources,
          communityGames: voice.reply.communityGames,
          payment: voice.reply.payment,
        ),
      ]);

      if (proposal != null &&
          panelIsActive() &&
          voice.confirmationId == confirmationId &&
          _canConfirmVoice(proposal)) {
        switch (voice.decision) {
          case 'accepted':
            await confirm(proposal);
          case 'declined':
            _declined.add(proposal);
        }
      }
      return generation == _generation ? voice : null;
    } on ApiException catch (error) {
      if (generation == _generation) {
        final message = switch (error.statusCode) {
          401 => 'Bạn cần đăng nhập lại để trò chuyện bằng giọng nói.',
          413 => 'Bản ghi quá dài. Bạn hãy thử nói ngắn hơn.',
          422 => 'Chưa nghe rõ lời nói. Bạn hãy thử ghi lại.',
          _ => error.message,
        };
        _turns.add(ChatTurn(role: 'assistant', content: message));
      }
      return null;
    } catch (_) {
      if (generation == _generation) {
        _turns.add(
          const ChatTurn(
            role: 'assistant',
            content:
                'Chưa xử lý được bản ghi. Bạn có thể thử lại hoặc nhập chữ.',
          ),
        );
      }
      return null;
    } finally {
      if (generation == _generation) {
        _turns.remove(pending);
        _isSending = false;
        notifyListeners();
      }
    }
  }

  bool _canConfirmVoice(BookingProposal proposal) =>
      !isDeclined(proposal) &&
      bookingIdOf(proposal) == null &&
      _turns.any((turn) => identical(turn.proposal, proposal));

  void clear() {
    _generation++;
    _isSending = false;
    final greeting = _turns.first;
    _turns
      ..clear()
      ..add(greeting);
    _confirmedBookingIds.clear();
    _declined.clear();
    _idempotencyKeys.clear();
    notifyListeners();
  }

  // ------------------------------------------------------------- xác nhận

  /// Tạo đơn thật sau khi khách xác nhận trên thẻ, bằng nút hoặc giọng nói.
  ///
  /// Trả về id đơn, hoặc null nếu thất bại.
  Future<int?> confirm(BookingProposal proposal) async {
    final key = _proposalKey(proposal);
    if (proposal.recurring?.canBook == false ||
        isDeclined(proposal) ||
        _confirmedBookingIds.containsKey(key) ||
        _confirming != null) {
      return null;
    }

    final generation = _generation;
    _confirming = key;
    notifyListeners();

    final idempotencyKey = _idempotencyKeys.putIfAbsent(
      key,
      () => 'ai-${DateTime.now().microsecondsSinceEpoch}-${proposal.clubId}',
    );

    int bookingId = BookingRepository.failed;
    List<BookingPaymentChoice> paymentChoices = const [];
    String? failureMessage;
    final recurring = proposal.recurring;
    try {
      if (recurring != null) {
        final receipt = await _booking.submitRecurring(
          recurring,
          idempotencyKey: idempotencyKey,
        );
        bookingId = receipt.bookingIds.first;
        final sameCount =
            receipt.bookingIds.length == recurring.occurrences.length;
        paymentChoices = [
          for (final (index, id) in receipt.bookingIds.indexed)
            BookingPaymentChoice(
              id,
              sameCount ? recurring.occurrences[index].date : null,
            ),
        ];
      } else {
        bookingId = await _booking.createBooking(
          proposal.toBooking(),
          idempotencyKey: idempotencyKey,
        );
        if (bookingId != BookingRepository.failed) {
          paymentChoices = [
            BookingPaymentChoice(bookingId, proposal.bookingDate),
          ];
        }
      }
    } on ApiException catch (error) {
      failureMessage = error.message;
    } catch (_) {
      // Preserve the request key if the customer retries after a network error.
    } finally {
      _confirming = null;
    }
    if (generation != _generation) {
      notifyListeners();
      return null;
    }

    if (bookingId == BookingRepository.failed) {
      _turns.add(
        ChatTurn(
          role: 'assistant',
          content:
              failureMessage ??
              'Mình chưa đặt được sân. Bạn có thể thử lại hoặc yêu cầu '
                  'trợ lý lấy báo giá mới cho khung giờ này.',
        ),
      );
      notifyListeners();
      return null;
    }

    _confirmedBookingIds[key] = bookingId;
    _turns.add(
      ChatTurn(
        role: 'assistant',
        paymentChoices: paymentChoices,
        content:
            recurring != null
                ? 'Đã đặt ${recurring.occurrences.length} buổi tại ${proposal.clubName}, sân ${proposal.fieldName}. '
                    'Các đơn đã có trong Lịch sử đặt sân.'
                : 'Đặt sân thành công! Đơn #$bookingId — ${proposal.clubName}, '
                    'sân ${proposal.fieldName}, ${proposal.bookingDate} '
                    '${proposal.timeRange}. Bạn xem lại trong tab "Lịch sử" nhé.',
      ),
    );
    notifyListeners();
    return bookingId;
  }

  /// Hai đề nghị khác nhau về sân, ngày hoặc giờ là hai đơn khác nhau.
  String _proposalKey(BookingProposal p) =>
      '${p.clubId}|${p.bookingDate}|${p.fieldName}|${p.timeRange}|${p.recurring?.request.untilDate ?? ''}';
}
