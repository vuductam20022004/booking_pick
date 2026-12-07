import 'package:flutter/material.dart';

import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/booking/presentation/screens/booking_history_screen.dart';
import '../../features/booking/presentation/screens/booking_screen.dart';
import '../../features/court/presentation/screens/all_courts_screen.dart';
import '../../features/home/presentation/screens/main_shell_screen.dart';
import '../../features/notification/presentation/screens/notification_screen.dart';
import '../../features/owner/presentation/screens/owner_auth_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/social/presentation/social_screen.dart';

/// Khai báo route tập trung.
///
/// Chỉ đăng ký ở đây những màn hình KHÔNG cần tham số, nên push được bằng
/// `Navigator.pushNamed(context, AppRoutes.home)`.
///
/// Các màn hình cần tham số (chi tiết sân, chọn khung giờ, thanh toán...) vẫn
/// push bằng `MaterialPageRoute` để giữ an toàn kiểu lúc biên dịch — truyền
/// qua `arguments` sẽ phải ép kiểu lúc chạy và dễ crash. Khi nào muốn chuyển
/// hẳn sang named route có tham số thì dùng `onGenerateRoute` bên dưới.
class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';

  /// Khung chính có bottom navigation.
  static const String home = '/home';

  static const String allCourts = '/courts';
  static const String bookingList = '/bookings';
  static const String bookingHistory = '/bookings/history';
  static const String notifications = '/notifications';
  static const String chat = '/chat';
  static const String profile = '/profile';
  static const String ownerLogin = '/owner/login';

  static Map<String, WidgetBuilder> get routes => {
    splash: (_) => const SplashScreen(),
    login: (_) => const LoginScreen(),
    register: (_) => RegisterScreen(),
    home: (_) => const MainShellScreen(),
    allCourts: (_) => AllCourtsScreen(),
    bookingList: (_) => BookingScreen(),
    bookingHistory: (_) => BookingHistoryScreen(),
    notifications: (_) => NotificationScreen(),
    chat: (_) => const SocialScreen(),
    profile: (_) => ProfileScreen(),
    ownerLogin: (_) => const OwnerAuthScreen(),
  };
}
