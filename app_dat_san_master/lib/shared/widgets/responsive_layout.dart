import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Các mốc kích thước màn hình chuẩn cho Mobile, Tablet và Chrome Desktop.
///
/// Ngưỡng `desktop = 960` đảm bảo toàn bộ test mặc định `800x600` của Flutter
/// giữ nguyên luồng single-pane chuẩn, trong khi trình duyệt Chrome Desktop
/// (`1024px–1920px`) hiển thị bố cục rộng chuyên nghiệp.
class AppBreakpoints {
  const AppBreakpoints._();

  static const double compact = 600;
  static const double medium = 720;
  static const double desktop = 960;
  static const double wide = 1280;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= compact && width < desktop;
  }

  /// Số cột hợp lý cho danh sách thẻ sân / lịch sử trên màn hình rộng.
  static int courtColumns(double width) {
    if (width >= 1200) return 3;
    if (width >= 740) return 2;
    return 1;
  }

  /// Số cột cho lưới sân dạng compact (`BookingScreen`).
  static int compactGridColumns(double width) {
    if (width >= 1240) return 4;
    if (width >= 900) return 3;
    return 2;
  }
}

/// Bọc nội dung có giới hạn chiều rộng tối đa và căn giữa trên Chrome Web.
class ResponsiveCenter extends StatelessWidget {
  const ResponsiveCenter({
    super.key,
    required this.child,
    this.maxWidth = 1120,
    this.padding = EdgeInsets.zero,
    this.alignment = Alignment.topCenter,
    this.heightFactor,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final AlignmentGeometry alignment;
  final double? heightFactor;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      heightFactor: heightFactor,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Nhãn trạng thái ngữ nghĩa (dùng cho đơn đặt, thanh toán, kèo Xé vé, đề xuất AI).
enum StatusTone { success, warning, danger, info, brand, momo, neutral }

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
    this.icon,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;

  (Color bg, Color fg, Color border) get _palette => switch (tone) {
        StatusTone.success => (
            AppColors.successSoft,
            const Color(0xFF065F46),
            const Color(0xFFA7F3D0),
          ),
        StatusTone.warning => (
            AppColors.warningSoft,
            const Color(0xFF92400E),
            const Color(0xFFFDE68A),
          ),
        StatusTone.danger => (
            AppColors.errorSoft,
            const Color(0xFF991B1B),
            const Color(0xFFFECACA),
          ),
        StatusTone.info => (
            AppColors.infoSoft,
            const Color(0xFF075985),
            const Color(0xFFBAE6FD),
          ),
        StatusTone.brand => (
            AppColors.primarySoft,
            AppColors.primaryDark,
            AppColors.primaryLight,
          ),
        StatusTone.momo => (
            AppColors.momoSoft,
            AppColors.momo,
            const Color(0xFFFBCFE8),
          ),
        StatusTone.neutral => (
            AppColors.surfaceMuted,
            AppColors.textSecondary,
            AppColors.border,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = _palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Khung thẻ nổi đồng bộ có đổ bóng mềm và viền mảnh.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = 18,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double radius;
  final Color color;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor),
        boxShadow: AppColors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: Padding(padding: padding, child: child),
              ),
            ),
    );
    return box;
  }
}
