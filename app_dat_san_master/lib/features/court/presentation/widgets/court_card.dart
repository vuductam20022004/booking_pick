import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_detail_screen.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/diem_sao_chip.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/khoang_cach_chip.dart';
import 'package:app_dat_san_master/shared/widgets/app_network_image.dart';

/// Thẻ sân dùng cho cả dải ngang Trang chủ (`compact: true`) và danh sách/lưới sân.
class CourtCard extends StatelessWidget {
  const CourtCard({super.key, required this.court, this.compact = false});

  final Map<String, dynamic> court;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final openHours = court['gioMoCua']?.toString().trim();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CourtDetailScreen(court: court),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                children: [
                  AppNetworkImage(
                    url: court['images']?.toString(),
                    height: compact ? 114 : 172,
                    width: double.infinity,
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 52,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.38),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: DiemSaoChip(court: court),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: KhoangCachChip(khoangCachKm: court['khoangCachKm']),
                  ),
                ],
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 12 : 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      court['nameSan']?.toString() ?? 'Sân chưa đặt tên',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: compact ? 15 : 16.5,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            court['diaChi']?.toString() ?? 'Đang cập nhật địa chỉ',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (!compact && openHours != null && openHours.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 14.5,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              openHours,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!compact) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.local_offer_outlined,
                              size: 15,
                              color: AppColors.primaryDark,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Xem bảng giá theo khung giờ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.primaryDark,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: AppColors.primaryDark,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
