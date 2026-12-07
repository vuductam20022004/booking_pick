import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_detail_screen.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/diem_sao_chip.dart';
import 'package:app_dat_san_master/shared/widgets/app_network_image.dart';

/// Thẻ sân dạng ô cho lưới ở màn "Đặt Sân" (tự co giãn tỷ lệ ảnh đẹp trên cả Web và Mobile).
class CourtGridCard extends StatelessWidget {
  const CourtGridCard({super.key, required this.court});

  final Map<String, dynamic> court;

  String? get _name => _text(court['nameSan']);
  String? get _address => _text(court['diaChi']);
  bool get _isIncomplete => _name == null;

  static String? _text(Object? value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }

  @override
  Widget build(BuildContext context) {
    final openHours = _text(court['gioMoCua']);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _isIncomplete
              ? null
              : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CourtDetailScreen(court: court),
                    ),
                  ),
          child: Opacity(
            opacity: _isIncomplete ? 0.52 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 54,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppNetworkImage(
                        url: _text(court['images']),
                        width: double.infinity,
                        height: double.infinity,
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: DiemSaoChip(court: court, hienSoLuot: false),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 46,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _name ?? 'Sân chưa có thông tin',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: _isIncomplete
                                ? AppColors.textSecondary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 13,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                _address ?? 'Chưa có địa chỉ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (openHours != null)
                          Row(
                            children: [
                              const Icon(
                                Icons.schedule_rounded,
                                size: 12.5,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  openHours,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
