import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/core/network/api_endpoints.dart';

class AppNotification {
  final int id;
  final String title;
  final String message;
  final bool read;
  final String type;
  final int? relatedId;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.read,
    required this.type,
    this.relatedId,
    this.createdAt,
  });

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      read: read ?? this.read,
      type: type,
      relatedId: relatedId,
      createdAt: createdAt,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      read: json['read'] == true || json['isRead'] == true,
      type: (json['type'] ?? 'SYSTEM').toString(),
      relatedId: (json['relatedId'] as num?)?.toInt(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
    );
  }
}

class NotificationRepository {
  final ApiClient _api;

  NotificationRepository({ApiClient? apiClient})
      : _api = apiClient ?? ApiClient();

  Future<List<AppNotification>> fetchAll() async {
    final data = await _api.get(ApiEndpoints.notifications);
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> markAsRead(int id) async {
    await _api.put(ApiEndpoints.notificationRead(id), body: const {});
  }

  Future<void> markAllAsRead() async {
    await _api.put(ApiEndpoints.notificationsReadAll, body: const {});
  }
}
