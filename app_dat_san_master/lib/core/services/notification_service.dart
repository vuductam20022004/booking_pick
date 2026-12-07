import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../constants/app_assets.dart';

/// Handler chạy khi app ở background / bị kill.
///
/// BẮT BUỘC là hàm top-level (không phải method của class) vì Flutter chạy nó
/// trong một isolate riêng.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('[FCM] Background message: ${message.messageId}');
}

/// Toàn bộ phần khởi tạo Firebase + push notification.
///
/// Trước refactor khoảng 90 dòng này nằm thẳng trong `main()`, lẫn với việc
/// dựng provider và dựng MaterialApp.
class NotificationService {
  const NotificationService._();

  /// Kênh thông báo Android. `id` phải trùng với `android_channel_id`
  /// mà backend gửi kèm, nếu không Android sẽ không hiện popup.
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'high_importance_channel_v2',
    'High Importance Notifications',
    description: 'This channel is used for important notifications.',
    importance: Importance.max,
    playSound: true,
    sound: RawResourceAndroidNotificationSound(AppAssets.notificationSound),
  );

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// Gọi một lần trong `main()` sau `Firebase.initializeApp()`.
  static Future<void> init() async {
    await _requestPermission();

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Chủ yếu cho iOS: cho phép hiện banner khi app đang mở.
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    await _setUpLocalNotifications();

    // Android không tự hiện notification khi app đang foreground,
    // nên phải tự show bằng flutter_local_notifications.
    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    await _logFcmToken();
  }

  static Future<void> _requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('[FCM] Quyen thong bao: ${settings.authorizationStatus}');
  }

  static Future<void> _setUpLocalNotifications() async {
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings(AppAssets.androidNotificationIcon),
    );
    await _localNotifications.initialize(initSettings);
  }

  static void _showForegroundNotification(RemoteMessage message) {
    final notification = message.notification;
    final android = notification?.android;
    if (notification == null || android == null) return;

    _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          icon: AppAssets.androidNotificationIcon,
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          sound: const RawResourceAndroidNotificationSound(AppAssets.notificationSound),
        ),
      ),
    );
  }

  /// Lấy FCM token của thiết bị. Dùng cả khi đồng bộ token lên backend.
  static Future<String?> getDeviceToken() async {
    if (kIsWeb) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('[FCM] Loi khi lay token: $e');
      return null;
    }
  }

  static Future<void> _logFcmToken() async {
    final token = await getDeviceToken();
    debugPrint('[FCM] Device token: $token');
  }
}
