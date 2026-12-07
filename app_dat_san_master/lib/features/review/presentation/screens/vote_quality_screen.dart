import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/slot_picker_screen.dart';
import 'package:app_dat_san_master/features/booking/presentation/widgets/booked_addons_panel.dart';
import 'package:app_dat_san_master/features/community/presentation/booking_game_panel.dart';
import 'package:app_dat_san_master/features/review/presentation/widgets/rating_dialog.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class VoteQualityScreen extends StatefulWidget {
  final Map<String, dynamic> bookingData;
  const VoteQualityScreen({super.key, required this.bookingData});

  @override
  State<VoteQualityScreen> createState() => _VoteQualityScreenState();
}

class _VoteQualityScreenState extends State<VoteQualityScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  static String _shortTime(String value) =>
      value.length >= 5 ? value.substring(0, 5) : value;

  static String _formatDate(String value) {
    final parsed = DateTime.tryParse(value);
    return parsed == null ? value : DateFormat('dd/MM/yyyy').format(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết đơn đặt sân'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Thông tin đặt sân'),
            Tab(text: 'QR Check-in'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBookingInfoTab(context),
          _buildQrTab(context),
        ],
      ),
    );
  }

  Widget _buildQrTab(BuildContext context) {
    final booking = widget.bookingData;
    final detailId = (booking['bookingDetailId'] as num?)?.toInt() ?? 0;
    final bookingId = (booking['bookingId'] as num?)?.toInt() ?? detailId;
    final tenSan = booking['tenSan']?.toString() ?? 'Sân Pickleball';
    final date = _formatDate(booking['bookingDate']?.toString() ?? '');
    final field = booking['fieldId']?.toString() ?? '';
    final start = _shortTime(booking['timeStart']?.toString() ?? '');
    final end = _shortTime(booking['timeEnd']?.toString() ?? '');

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SurfaceCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const StatusPill(
                  label: 'VÉ CHECK-IN ĐIỆN TỬ',
                  tone: StatusTone.brand,
                  icon: Icons.verified_outlined,
                ),
                const SizedBox(height: 14),
                Text(
                  tenSan,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '$date · Sân $field · $start–$end',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SizedBox.square(
                    dimension: 200,
                    child: QrImageView(
                      data: 'DATSAN:$bookingId:$detailId:$field:$date',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Mã lịch #$detailId',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Đưa mã QR này tại quầy lễ tân khi đến nhận sân.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookingInfoTab(BuildContext context) {
    final booking = widget.bookingData;

    final String tenNguoiDat =
        booking['tenNguoiDat']?.toString() ?? 'Khách đặt sân';
    final String phoneNguoiDat =
        booking['phoneNguoiDat']?.toString() ?? 'Đang cập nhật';
    final String tenSan =
        booking['tenSan']?.toString() ?? 'Không rõ tên sân';
    final String diaChiSan =
        booking['diaChiSan']?.toString() ?? 'Không có địa chỉ';
    final String bookingDate = booking['bookingDate']?.toString() ?? '';
    final String timeStart = booking['timeStart']?.toString() ?? '';
    final String timeEnd = booking['timeEnd']?.toString() ?? '';
    final int bookingDetailId =
        (booking['bookingDetailId'] as num?)?.toInt() ?? 0;
    final String phoneChuSan = booking['phoneChuSan']?.toString() ?? '';
    final String fieldId = booking['fieldId']?.toString() ?? '';

    final int? trangThai = (booking['trangThaiCheckIn'] as num?)?.toInt();
    final bookingId = (booking['bookingId'] as num?)?.toInt();
    final bool canReview = booking['canReview'] == true;

    final (String textTrangThai, StatusTone statusTone) = switch (trangThai) {
      0 => ('Chờ chủ sân xác nhận', StatusTone.warning),
      1 => ('Chủ sân đã xác nhận', StatusTone.success),
      3 => ('Đã thanh toán online MoMo', StatusTone.momo),
      -1 => ('Từ chối', StatusTone.danger),
      _ => canReview
          ? ('Đã thanh toán', StatusTone.success)
          : ('Đã ghi nhận lịch', StatusTone.brand),
    };

    final int sanId = (booking['sanId'] as num?)?.toInt() ?? 0;
    final int userId = (booking['userId'] as num?)?.toInt() ?? 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      child: ResponsiveCenter(
        maxWidth: 740,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SurfaceCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tenSan,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              diaChiSan,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(label: textTrangThai, tone: statusTone),
                    ],
                  ),
                  const Divider(height: 24),
                  _InfoRow(
                    icon: Icons.calendar_today_outlined,
                    label: 'Ngày chơi',
                    value: _formatDate(bookingDate),
                  ),
                  const SizedBox(height: 10),
                  _InfoRow(
                    icon: Icons.sports_tennis_outlined,
                    label: 'Sân & Khung giờ',
                    value:
                        '${fieldId.isEmpty ? 'Sân tiêu chuẩn' : 'Sân $fieldId'} · ${_shortTime(timeStart)} – ${_shortTime(timeEnd)}',
                  ),
                  if (bookingDetailId > 0) ...[
                    const SizedBox(height: 10),
                    _InfoRow(
                      icon: Icons.confirmation_number_outlined,
                      label: 'Mã đặt lịch',
                      value: '#$bookingDetailId',
                    ),
                  ],
                  const Divider(height: 24),
                  _InfoRow(
                    icon: Icons.person_outline_rounded,
                    label: 'Người đặt',
                    value: '$tenNguoiDat · $phoneNguoiDat',
                  ),
                  if (phoneChuSan.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _InfoRow(
                      icon: Icons.support_agent_rounded,
                      label: 'Liên hệ sân',
                      value: phoneChuSan,
                    ),
                  ],
                ],
              ),
            ),
            if (bookingId != null)
              BookedAddonsPanel(
                key: ValueKey(bookingId),
                bookingId: bookingId,
              ),
            if (bookingDetailId > 0 &&
                trangThai != -1 &&
                BookingGamePanel.isUpcoming(bookingDate, timeStart))
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: BookingGamePanel(
                  key: ValueKey('game-$bookingDetailId'),
                  slotId: bookingDetailId,
                ),
              ),
            const SizedBox(height: 16),
            SurfaceCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sanId > 0)
                    FilledButton.icon(
                      icon: const Icon(Icons.replay_rounded, size: 19),
                      label: const Text('Đặt lại sân'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SlotPickerScreen(
                            id: sanId,
                            nameSan: tenSan,
                            diaChi: diaChiSan,
                            preferredField: fieldId,
                          ),
                        ),
                      ),
                    ),
                  if (sanId > 0) const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      showRatingDialog(
                        context,
                        sanId: sanId,
                        userId: userId,
                      );
                    },
                    icon: const Icon(Icons.star_outline_rounded, size: 19),
                    label: const Text('Đánh giá sân'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.primary),
        const SizedBox(width: 8),
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
