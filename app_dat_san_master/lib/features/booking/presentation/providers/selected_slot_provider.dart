import 'package:flutter/material.dart';

/// State các ô khung giờ người dùng đang chọn trên lưới đặt sân.
/// Đổi tên từ `SelectedSlotProvider`.
///
/// Mỗi ô lưu bằng [Offset] với `dx` = chỉ số dòng (sân), `dy` = chỉ số cột
/// (khung giờ) — giữ đúng cách biểu diễn của code cũ để màn hình chọn giờ và
/// màn hình thanh toán không phải sửa.
class SelectedSlotProvider extends ChangeNotifier {
  final Set<Offset> _selectedSlots = {};

  Set<Offset> get selectedSlots => _selectedSlots;

  bool get hasSelection => _selectedSlots.isNotEmpty;

  int get selectedCount => _selectedSlots.length;

  bool isSelected(int row, int col) =>
      _selectedSlots.contains(Offset(row.toDouble(), col.toDouble()));

  void toggleSlot(int row, int col) {
    final slot = Offset(row.toDouble(), col.toDouble());
    if (!_selectedSlots.remove(slot)) {
      _selectedSlots.add(slot);
    }
    notifyListeners();
  }

  void replaceSlots(Iterable<Offset> slots) {
    _selectedSlots
      ..clear()
      ..addAll(slots);
    notifyListeners();
  }

  void clearSlots() => replaceSlots(const []);
}
