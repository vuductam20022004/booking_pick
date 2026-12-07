import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';

/// Nhãn khoảng cách trên thẻ sân, ví dụ "2,4 km".
class KhoangCachChip extends StatelessWidget {
  const KhoangCachChip({super.key, required this.khoangCachKm, this.nen});

  final dynamic khoangCachKm;
  final Color? nen;

  static String? dinhDang(dynamic giaTri) {
    final km = giaTri is num ? giaTri.toDouble() : double.tryParse('$giaTri');
    if (km == null || km < 0) return null;
    if (km < 1) return '${(km * 1000).round()} m';
    return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  @override
  Widget build(BuildContext context) {
    final chu = dinhDang(khoangCachKm);
    if (chu == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: nen ?? AppColors.primaryDark.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.near_me_rounded, color: AppColors.pickleLime, size: 12.5),
          const SizedBox(width: 4),
          Text(
            chu,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dải nhắc gọn gàng khi không lấy được vị trí GPS.
class NhacViTri extends StatelessWidget {
  const NhacViTri({
    super.key,
    required this.thongDiep,
    required this.onMoCaiDat,
    required this.onThuLai,
  });

  final String thongDiep;
  final VoidCallback onMoCaiDat;
  final VoidCallback onThuLai;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.location_off_outlined,
            size: 18,
            color: Color(0xFF92400E),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              thongDiep,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: Color(0xFF78350F),
              ),
            ),
          ),
          TextButton(
            onPressed: onThuLai,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('Thử lại', style: TextStyle(fontSize: 12.5)),
          ),
          TextButton(
            onPressed: onMoCaiDat,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: const Text('Cài đặt', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
