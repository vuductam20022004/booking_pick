import 'package:flutter/material.dart';

/// Bảng màu chuẩn của hệ thống Đặt sân Pickleball.
///
/// Phong cách: Modern Athletic Club — Emerald sâu kết hợp Slate trung tính sắc nét,
/// giúp thẻ trắng nổi khối rõ ràng trên cả màn hình Chrome rộng và Mobile.
class AppColors {
  const AppColors._();

  /// Màu thương hiệu chính — Deep Court Emerald.
  static const Color primary = Color(0xFF0B7A6B);
  static const Color primaryDark = Color(0xFF065449);
  static const Color primaryDeep = Color(0xFF043830);
  static const Color primaryLight = Color(0xFFC6EBE4);
  static const Color primarySoft = Color(0xFFE8F6F3);

  /// Giữ lại cho các widget còn tham chiếu `primarySwatch`.
  static const MaterialColor primarySwatch = Colors.teal;

  /// Màu nhấn: sao đánh giá, điểm nổi bật, bóng Pickleball.
  static const Color accent = Color(0xFFF59E0B);
  static const Color accentSoft = Color(0xFFFEF3C7);
  static const Color pickleLime = Color(0xFFD4E157);

  /// Bề mặt & nền phân lớp.
  static const Color background = Color(0xFFF3F6F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF8FAFC);

  /// Chữ & đường viền.
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color divider = Color(0xFFE6ECF2);
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderStrong = Color(0xFFCBD5E1);

  /// Màu ngữ nghĩa trạng thái.
  static const Color success = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFD1FAE5);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFEF4444);
  static const Color errorSoft = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0EA5E9);
  static const Color infoSoft = Color(0xFFE0F2FE);

  /// Nhận diện cổng thanh toán MoMo.
  static const Color momo = Color(0xFFA50064);
  static const Color momoSoft = Color(0xFFFDF2F8);

  /// Màu ô khung giờ trong lưới đặt sân.
  static const Color slotFree = Color(0xFFFFFFFF);
  static const Color slotFreeBorder = Color(0xFFCBD5E1);
  static const Color slotSelected = primary;
  static const Color slotBooked = Color(0xFFFEE2E2);
  static const Color slotBookedBorder = Color(0xFFFCA5A5);
  static const Color slotClosed = Color(0xFFF1F5F9);

  /// Màu cho skeleton lúc đang tải.
  static const Color skeletonBase = Color(0xFFE5EAF0);
  static const Color skeletonHighlight = Color(0xFFF4F7FA);

  /// Đổ bóng mềm cho thẻ nội dung trên nền sáng.
  static const List<BoxShadow> cardShadow = [
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x050F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  /// Đổ bóng nổi cho thanh điều hướng và hộp thoại.
  static const List<BoxShadow> elevatedShadow = [
    BoxShadow(
      color: Color(0x140F172A),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}
