import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/services/notification_service.dart';

/// Điểm vào của app — chỉ làm đúng việc bootstrap.
///
/// Trước refactor file này dài 318 dòng: 60 dòng code cũ bị comment, cấu hình
/// Firebase/notification, danh sách provider, `MaterialApp` và cả màn hình
/// bottom navigation đều nằm chung một chỗ. Nay tách thành:
///   - `app/app.dart`                               -> MaterialApp + provider
///   - `app/routes/app_routes.dart`                 -> khai báo route
///   - `app/theme/`                                 -> theme, màu
///   - `core/di/app_providers.dart`                 -> danh sách provider
///   - `core/services/notification_service.dart`    -> Firebase + FCM
///   - `features/home/.../main_shell_screen.dart`   -> bottom navigation
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    await Firebase.initializeApp();
    await NotificationService.init();
  }

  runApp(const DatSanApp());
}
