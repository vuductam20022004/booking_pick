import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Ảnh tải từ mạng, có sẵn trạng thái đang tải và khung thay thế sang trọng khi lỗi.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    this.height,
    this.width,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholderIcon = Icons.sports_tennis,
  });

  final String? url;
  final double? height;
  final double? width;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final image = (url == null || url!.trim().isEmpty)
        ? _fallback()
        : Image.network(
            url!,
            height: height,
            width: width,
            fit: fit,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return _box(
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      value: progress.expectedTotalBytes != null
                          ? progress.cumulativeBytesLoaded /
                              progress.expectedTotalBytes!
                          : null,
                    ),
                  ),
                ),
              );
            },
            errorBuilder: (_, __, ___) => _fallback(),
          );

    if (borderRadius == null) return image;
    return ClipRRect(borderRadius: borderRadius!, child: image);
  }

  Widget _fallback() => _box(
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.72),
              shape: BoxShape.circle,
            ),
            child: Icon(
              placeholderIcon,
              size: 26,
              color: AppColors.primaryDark.withValues(alpha: 0.7),
            ),
          ),
        ),
      );

  Widget _box({required Widget child}) => Container(
        height: height,
        width: width,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFE6F3F0),
              Color(0xFFD9ECE7),
            ],
          ),
        ),
        child: child,
      );
}
