import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../data/auth_repository.dart';

/// State màn hình đăng ký.
class RegisterProvider extends ChangeNotifier {
  RegisterProvider({AuthRepository? repository})
      : _repository = repository ?? AuthRepository();

  final AuthRepository _repository;

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;

  /// Thông điệp lỗi. Nhờ envelope lỗi của backend mà giờ đây đã là câu tiếng
  /// Việt hiển thị được luôn (ví dụ "Email đã được sử dụng!"), thay vì chuỗi
  /// `Exception: ...` như code cũ.
  String? get error => _error;

  Future<bool> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    bool success = false;
    try {
      success = await _repository.register(
        fullName: name,
        phone: phone,
        email: email,
        password: password,
      );
      if (!success) {
        _error = 'Đăng ký thất bại, vui lòng thử lại.';
      }
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Đăng ký thất bại, vui lòng thử lại.';
      debugPrint('[RegisterProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
    return success;
  }
}
