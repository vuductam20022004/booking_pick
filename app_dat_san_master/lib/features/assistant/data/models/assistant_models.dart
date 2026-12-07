import '../../../booking/data/models/booking.dart';
import '../../../booking/data/models/booking_detail.dart';
import '../../../booking/data/models/booking_payment.dart';
import '../../../booking/data/models/recurring_booking.dart';

/// Một lượt trong hội thoại.
class ChatTurn {
  final String role; // 'user' hoặc 'assistant'
  final String content;

  /// Chỉ lượt của trợ lý mới có — là đề nghị đặt sân kèm giá từ server.
  final BookingProposal? proposal;
  final List<CommunityGamePreview> communityGames;
  final BookingPayment? payment;
  final List<BookingPaymentChoice> paymentChoices;

  /// Các tài liệu trợ lý đã đọc để trả lời. Giữ lại để đối soát khi câu trả
  /// lời sai: biết ngay nó dựa vào đâu thay vì phải đoán.
  final List<String> sources;

  /// Đánh dấu lượt đang chờ trả lời, để vẽ chấm "đang gõ".
  final bool isPending;

  const ChatTurn({
    required this.role,
    required this.content,
    this.proposal,
    this.communityGames = const [],
    this.payment,
    this.paymentChoices = const [],
    this.sources = const [],
    this.isPending = false,
  });

  bool get isUser => role == 'user';

  /// Chỉ gửi lên những gì AI service cần. Không gửi `proposal` và `sources`:
  /// chúng là kết quả, không phải lịch sử hội thoại.
  Map<String, String> toApiJson() => {'role': role, 'content': content};
}

class BookingPaymentChoice {
  const BookingPaymentChoice(this.bookingId, this.bookingDate);

  final int bookingId;
  final String? bookingDate;
}

/// Đề nghị đặt sân do trợ lý dựng, **đã hỏi giá ở server**.
///
/// Trợ lý không có quyền tạo đơn. Nó chỉ dựng đề nghị này; app mới là nơi gọi
/// `POST /api/bookings` sau khi người dùng bấm xác nhận — xem
/// [toBooking].
class BookingProposal {
  final int clubId;
  final String clubName;
  final String bookingDate;
  final String fieldName;
  final List<ProposalItem> items;
  final int totalHour;
  final int totalPrice;
  final CourtPreview? court;
  final RecurringBookingPreview? recurring;

  const BookingProposal({
    required this.clubId,
    required this.clubName,
    required this.bookingDate,
    required this.fieldName,
    required this.items,
    required this.totalHour,
    required this.totalPrice,
    this.court,
    this.recurring,
  });

  static BookingProposal? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, dynamic>();

    final items =
        (map['items'] as List?)
            ?.map(ProposalItem.tryParse)
            .whereType<ProposalItem>()
            .toList() ??
        const <ProposalItem>[];
    final rawRecurring = map['recurring'];
    final recurring =
        rawRecurring is Map<String, dynamic>
            ? RecurringBookingPreview.fromJson(rawRecurring)
            : null;
    if (items.isEmpty && recurring == null) return null;

    return BookingProposal(
      clubId: (map['clubId'] as num?)?.toInt() ?? 0,
      clubName: map['clubName']?.toString() ?? 'Sân',
      bookingDate: map['bookingDate']?.toString() ?? '',
      fieldName: map['fieldName']?.toString() ?? '',
      items: items,
      totalHour: (map['totalHour'] as num?)?.toInt() ?? 0,
      totalPrice: (map['totalPrice'] as num?)?.toInt() ?? 0,
      court: CourtPreview.tryParse(map['court']),
      recurring: recurring,
    );
  }

  /// Giờ bắt đầu và giờ kết thúc của cả lượt đặt, dạng "19:00 - 20:00".
  String get timeRange {
    final series = recurring;
    if (series != null) {
      return '${_hhmm(series.request.timeStart)} - ${_hhmm(series.timeEnd)}';
    }
    if (items.isEmpty) return '';
    return '${_hhmm(items.first.timeStart)} - ${_hhmm(items.last.timeEnd)}';
  }

  int get durationMinutes =>
      recurring?.request.durationMinutes ?? items.length * 30;

  /// Đơn gửi lên backend khi người dùng bấm xác nhận.
  ///
  /// `totalPrice` lấy nguyên từ đề nghị, mà đề nghị thì lấy từ
  /// `POST /api/bookings/quote` — app không tự cộng lại. Server vẫn tính lại
  /// lần nữa lúc tạo đơn, nên đây chỉ là con số để hiển thị cho khớp.
  Booking toBooking({String paymentMethod = 'LATER'}) => Booking(
    clubId: clubId,
    bookingDate: bookingDate,
    totalHour: totalHour,
    totalPrice: totalPrice,
    expectedTotalPrice: totalPrice,
    paymentMethod: paymentMethod,
    details:
        items
            .map(
              (item) => BookingDetail(
                fieldId: item.fieldId,
                timeStart: item.timeStart,
                timeEnd: item.timeEnd,
                price: item.price,
              ),
            )
            .toList(),
  );

  static String _hhmm(String time) =>
      time.length >= 5 ? time.substring(0, 5) : time;
}

class CourtPreview {
  const CourtPreview({
    this.address,
    this.openHours,
    this.amenities,
    this.imageUrl,
  });

  final String? address, openHours, amenities, imageUrl;

  static CourtPreview? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final image = raw['imageUrl'];
    final uri = image is String ? Uri.tryParse(image) : null;
    final validImage =
        uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    return CourtPreview(
      address: raw['address']?.toString(),
      openHours: raw['openHours']?.toString(),
      amenities: raw['amenities']?.toString(),
      imageUrl: validImage ? image as String : null,
    );
  }
}

class CommunityGamePreview {
  const CommunityGamePreview({
    required this.id,
    required this.courtName,
    required this.address,
    required this.date,
    required this.start,
    required this.end,
    required this.seatsLeft,
  });

  final int id, seatsLeft;
  final String courtName, address, date, start, end;

  static CommunityGamePreview? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final seats = raw['seats_left'];
    if (id is! int || id <= 0 || seats is! int || seats <= 0) return null;
    return CommunityGamePreview(
      id: id,
      seatsLeft: seats,
      courtName: raw['court_name']?.toString() ?? 'Sân',
      address: raw['address']?.toString() ?? '',
      date: raw['date']?.toString() ?? '',
      start: raw['start']?.toString() ?? '',
      end: raw['end']?.toString() ?? '',
    );
  }
}

class ProposalItem {
  final String fieldId;
  final String timeStart;
  final String timeEnd;
  final int price;

  const ProposalItem({
    required this.fieldId,
    required this.timeStart,
    required this.timeEnd,
    required this.price,
  });

  static ProposalItem? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, dynamic>();
    final fieldId = map['fieldId']?.toString();
    final timeStart = map['timeStart']?.toString();
    final timeEnd = map['timeEnd']?.toString();
    if (fieldId == null || timeStart == null || timeEnd == null) return null;

    return ProposalItem(
      fieldId: fieldId,
      timeStart: timeStart,
      timeEnd: timeEnd,
      price: (map['price'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Câu trả lời của AI service.
class AssistantReply {
  final String answer;
  final String intent;
  final BookingProposal? proposal;
  final List<String> sources;
  final List<CommunityGamePreview> communityGames;
  final BookingPayment? payment;

  const AssistantReply({
    required this.answer,
    required this.intent,
    this.proposal,
    this.sources = const [],
    this.communityGames = const [],
    this.payment,
  });

  factory AssistantReply.fromJson(Map<String, dynamic> json) {
    final tool = json['tool'];
    final games =
        tool is Map && tool['name'] == 'find_community_games'
            ? tool['games']
            : null;
    return AssistantReply(
      answer: json['answer']?.toString() ?? '',
      intent: json['intent']?.toString() ?? '',
      proposal: BookingProposal.tryParse(json['proposal']),
      payment:
          tool is Map &&
                  tool['name'] == 'booking_payment' &&
                  tool['status'] == 'ok'
              ? BookingPayment.tryParse(tool['payment'])
              : null,
      sources:
          (json['sources'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      communityGames:
          games is List
              ? games
                  .map(CommunityGamePreview.tryParse)
                  .whereType<CommunityGamePreview>()
                  .toList()
              : const [],
    );
  }
}
