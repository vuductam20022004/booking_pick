import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../auth/data/auth_repository.dart';
import '../../data/models/user.dart';
import '../../data/profile_repository.dart';

/// State người dùng đang đăng nhập.
class UserProvider with ChangeNotifier {
  UserProvider({
    ProfileRepository? profileRepository,
    AuthRepository? authRepository,
  })  : _profileRepository = profileRepository ?? ProfileRepository(),
        _authRepository = authRepository ?? AuthRepository();

  final ProfileRepository _profileRepository;
  final AuthRepository _authRepository;

  User? _profileUser;
  bool _isLoading = true;
  String? _errorMessage;

  User? get profileUser => _profileUser;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  bool get isLoggedIn => _profileUser != null;

  Future<void> fetchProfileUsers() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _profileUser = await _profileRepository.fetchProfile();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[UserProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được thông tin người dùng.';
      debugPrint('[UserProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Đẩy FCM token của thiết bị lên backend để nhận push notification.
  ///
  /// So với code cũ: phần đọc SharedPreferences và ghép URL đã chuyển vào
  /// [ProfileRepository] / ApiClient, ở đây chỉ còn luồng nghiệp vụ.
  Future<void> syncFcmToken() async {
    if (!await TokenStorage.hasValidToken()) {
      debugPrint('[UserProvider] Chua dang nhap, bo qua sync FCM token');
      return;
    }

    if (_profileUser == null) {
      await fetchProfileUsers();
    }
    final userId = _profileUser?.id;
    if (userId == null) {
      debugPrint('[UserProvider] Khong lay duoc user id, bo qua sync FCM token');
      return;
    }

    final fcmToken = await NotificationService.getDeviceToken();
    if (fcmToken == null || fcmToken.isEmpty) return;

    try {
      await _profileRepository.updateFcmToken(userId: userId, fcmToken: fcmToken);
      debugPrint('[UserProvider] Dong bo FCM token thanh cong cho user $userId');
    } on ApiException catch (e) {
      debugPrint('[UserProvider] Dong bo FCM token that bai: $e');
    }
  }

  /// Đăng xuất: gọi API, xoá token và xoá state trong app.
  Future<void> logout() async {
    await _authRepository.logout();
    _profileUser = null;
    _errorMessage = null;
    notifyListeners();
  }
}
