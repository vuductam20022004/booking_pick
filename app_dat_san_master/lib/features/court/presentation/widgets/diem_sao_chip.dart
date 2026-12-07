import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';

/// Nhãn số sao trên thẻ sân, ví dụ "4,7 (12)".
class DiemSaoChip extends StatelessWidget {
  const DiemSaoChip({
    super.key,
    required this.court,
    this.nen,
    this.hienSoLuot = true,
  });

  final Map<String, dynamic> court;
  final Color? nen;
  final bool hienSoLuot;

  static double? diem(Map<String, dynamic> court) {
    final soLuot = soLuotDanhGia(court);
    if (soLuot == 0) return null;
    final giaTri = court['diemTrungBinh'];
    if (giaTri is num) return giaTri.toDouble();
    return double.tryParse('$giaTri');
  }

  static int soLuotDanhGia(Map<String, dynamic> court) {
    final giaTri = court['soLuotDanhGia'];
    if (giaTri is num) return giaTri.toInt();
    return int.tryParse('$giaTri') ?? 0;
  }

  static String moTaDayDu(Map<String, dynamic> court) {
    final d = diem(court);
    if (d == null) return 'Chưa có đánh giá';
    final soLuot = soLuotDanhGia(court);
    return '${_soChu(d)} · $soLuot đánh giá';
  }

  static String _soChu(double d) => d.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final d = diem(court);
    final soLuot = soLuotDanhGia(court);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
      decoration: BoxDecoration(
        color: nen ?? const Color(0xB80F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            d == null ? Icons.star_outline_rounded : Icons.star_rounded,
            color: AppColors.accent,
            size: 14.5,
          ),
          const SizedBox(width: 3),
          Text(
            d == null
                ? 'Chưa có'
                : (hienSoLuot ? '${_soChu(d)} ($soLuot)' : _soChu(d)),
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
