import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Hiệu ứng "xương" (skeleton) nhấp nháy khi đang tải dữ liệu.
///
/// Tự viết bằng [AnimationController] + gradient trượt, không thêm package
/// `shimmer` để khỏi nặng thêm dependency cho một hiệu ứng ngắn.
class AppShimmer extends StatefulWidget {
  const AppShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            // Dải sáng chạy từ trái sang phải.
            final slide = _controller.value * 2 - 1;
            return LinearGradient(
              begin: Alignment(slide - 1, 0),
              end: Alignment(slide + 1, 0),
              colors: const [
                AppColors.skeletonBase,
                AppColors.skeletonHighlight,
                AppColors.skeletonBase,
              ],
              stops: const [0.35, 0.5, 0.65],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Một khối xám bo góc, dùng làm "xương" cho skeleton.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.height = 14,
    this.width = double.infinity,
    this.radius = 8,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: AppColors.skeletonBase,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Skeleton cho một thẻ sân nằm ngang ở trang chủ.
class CourtCardSkeleton extends StatelessWidget {
  const CourtCardSkeleton({super.key, this.width = 250, this.height = 200});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Container(
        width: width,
        height: height,
        margin: const EdgeInsets.only(left: 16),
        decoration: BoxDecoration(
          color: AppColors.skeletonBase,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Container(
              width: width * 0.7,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 12, width: 120),
                  SizedBox(height: 6),
                  SkeletonBox(height: 10, width: 90),
                  SizedBox(height: 6),
                  SkeletonBox(height: 10, width: 50),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Skeleton cho một thẻ trong danh sách dọc (tất cả sân, lịch sử đặt).
class ListCardSkeleton extends StatelessWidget {
  const ListCardSkeleton({super.key, this.height = 110});

  final double height;

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: Container(
        height: height,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SkeletonBox(height: 14, width: 180),
            SizedBox(height: 10),
            SkeletonBox(height: 12, width: 120),
            SizedBox(height: 10),
            SkeletonBox(height: 12, width: 220),
          ],
        ),
      ),
    );
  }
}
