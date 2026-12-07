import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class SlotHoldEntry {
  const SlotHoldEntry({
    required this.fieldId,
    required this.timeStart,
    required this.clientId,
    required this.state,
    this.expiresAt,
  });

  final String fieldId;
  final String timeStart;
  final String clientId;
  final String state;
  final DateTime? expiresAt;

  bool get isLocked => state == 'LOCKED';
  bool get isSelecting => state == 'SELECTING';

  factory SlotHoldEntry.fromJson(Map<String, dynamic> json) {
    final rawExpiry = json['expiresAt']?.toString();
    return SlotHoldEntry(
      fieldId: json['fieldId']?.toString() ?? '',
      timeStart: json['timeStart']?.toString() ?? '',
      clientId: json['clientId']?.toString() ?? '',
      state: json['state']?.toString() ?? '',
      expiresAt: rawExpiry != null && rawExpiry.isNotEmpty
          ? DateTime.tryParse(rawExpiry)?.toUtc()
          : null,
    );
  }
}

class SlotSelectResponse {
  const SlotSelectResponse({
    required this.holds,
    required this.conflicts,
  });

  final List<SlotHoldEntry> holds;
  final List<Map<String, String>> conflicts;
}

class SlotLockResponse {
  const SlotLockResponse({
    required this.success,
    required this.holds,
    this.expiresAt,
    this.message,
  });

  final bool success;
  final List<SlotHoldEntry> holds;
  final DateTime? expiresAt;
  final String? message;
}

class SlotHoldRepository {
  SlotHoldRepository({ApiClient? apiClient})
      : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  Future<List<SlotHoldEntry>> fetchHolds(int clubId, String bookingDate) async {
    final res = await _api.get(
      ApiEndpoints.realtimeClubHolds(clubId),
      query: {'date': bookingDate},
    ) as Map<String, dynamic>;
    return _parseHolds(res['holds']);
  }

  Future<SlotSelectResponse> updateSelection({
    required int clubId,
    required String bookingDate,
    required String clientId,
    required List<Map<String, String>> slots,
  }) async {
    final res = await _api.post(
      ApiEndpoints.realtimeClubHoldsSelect(clubId),
      body: {
        'clientId': clientId,
        'bookingDate': bookingDate,
        'slots': slots,
      },
    ) as Map<String, dynamic>;
    final rawConflicts = res['conflicts'];
    final conflicts = <Map<String, String>>[];
    if (rawConflicts is List) {
      for (final item in rawConflicts) {
        if (item is Map) {
          conflicts.add({
            'fieldId': item['fieldId']?.toString() ?? '',
            'timeStart': item['timeStart']?.toString() ?? '',
          });
        }
      }
    }
    return SlotSelectResponse(
      holds: _parseHolds(res['holds']),
      conflicts: conflicts,
    );
  }

  Future<SlotLockResponse> lockSlots({
    required int clubId,
    required String bookingDate,
    required String clientId,
    required List<Map<String, String>> slots,
  }) async {
    try {
      final res = await _api.post(
        ApiEndpoints.realtimeClubHoldsLock(clubId),
        body: {
          'clientId': clientId,
          'bookingDate': bookingDate,
          'slots': slots,
        },
      ) as Map<String, dynamic>;
      final rawExpiry = res['expiresAt']?.toString();
      return SlotLockResponse(
        success: true,
        holds: _parseHolds(res['holds']),
        expiresAt: rawExpiry != null && rawExpiry.isNotEmpty
            ? DateTime.tryParse(rawExpiry)?.toUtc()
            : null,
        message: res['message']?.toString(),
      );
    } on ApiException catch (e) {
      return SlotLockResponse(
        success: false,
        holds: const [],
        message: e.message,
      );
    }
  }

  Future<void> releaseHolds({
    required int clubId,
    String? bookingDate,
    required String clientId,
    bool includeLocked = true,
  }) async {
    try {
      await _api.post(
        ApiEndpoints.realtimeClubHoldsRelease(clubId),
        body: {
          'clientId': clientId,
          if (bookingDate != null) 'bookingDate': bookingDate,
          'includeLocked': includeLocked,
        },
      );
    } catch (_) {
      // Bỏ qua lỗi mạng khi dọn dẹp lúc rời màn hình.
    }
  }

  static List<SlotHoldEntry> parseHoldsList(dynamic raw) => _parseHolds(raw);

  static List<SlotHoldEntry> _parseHolds(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => SlotHoldEntry.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}
