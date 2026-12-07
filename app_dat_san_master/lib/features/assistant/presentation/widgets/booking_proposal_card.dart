import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../booking/presentation/widgets/recurring_booking_details.dart';
import '../../../court/presentation/screens/court_detail_screen.dart';
import '../../data/models/assistant_models.dart';
import '../providers/assistant_provider.dart';

class BookingProposalCard extends StatelessWidget {
  const BookingProposalCard({
    super.key,
    required this.proposal,
    this.enabled = true,
    this.onVoiceConfirm,
  });

  final BookingProposal proposal;
  final bool enabled;
  final VoidCallback? onVoiceConfirm;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssistantProvider>();
    final theme = Theme.of(context);
    final bookingId = provider.bookingIdOf(proposal);
    final confirming = provider.isConfirming(proposal);
    final declined = provider.isDeclined(proposal);
    final pending = bookingId == null && !declined;
    final series = proposal.recurring;
    final canConfirm =
        enabled && !confirming && (series == null || series.canBook);
    final court = proposal.court;
    final imageUrl = court?.imageUrl;
    final date = DateTime.tryParse(proposal.bookingDate);
    final screenWidth = MediaQuery.sizeOf(context).width;

    final (String statusLabel, StatusTone statusTone) = bookingId != null
        ? (
            series == null
                ? 'Đã đặt · Đơn #$bookingId'
                : 'Đã đặt ${series.occurrences.length} buổi',
            StatusTone.success,
          )
        : declined
            ? ('Đã từ chối', StatusTone.danger)
            : (
                series == null ? 'Đề xuất đặt sân' : 'Đề xuất lịch hằng tuần',
                StatusTone.brand,
              );

    return Padding(
      padding: EdgeInsets.only(
        top: 6,
        left: screenWidth < 360 ? 12 : 36,
        bottom: 10,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 475),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: AppColors.cardShadow,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (imageUrl != null)
                  Semantics(
                    button: true,
                    label: 'Xem ảnh ${proposal.clubName}',
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ImagePreviewScreen(imageUrl: imageUrl),
                        ),
                      ),
                      child: SizedBox(
                        height: 146,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            AppNetworkImage(
                              url: imageUrl,
                              width: double.infinity,
                            ),
                            const Positioned(
                              bottom: 10,
                              right: 10,
                              child: CircleAvatar(
                                radius: 15,
                                backgroundColor: Colors.black54,
                                foregroundColor: Colors.white,
                                child: Icon(Icons.fullscreen_rounded, size: 19),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(label: statusLabel, tone: statusTone),
                      const SizedBox(height: 8),
                      Text(
                        proposal.clubName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (court?.address case final String address
                          when address.isNotEmpty)
                        _DetailLine(Icons.place_outlined, address),
                      if (court?.openHours case final String openHours
                          when openHours.isNotEmpty)
                        _DetailLine(
                          Icons.schedule_outlined,
                          'Mở cửa $openHours',
                        ),
                      if (court?.amenities case final String amenities
                          when amenities.isNotEmpty)
                        _DetailLine(Icons.sports_tennis_rounded, amenities),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primaryLight),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _DetailLine(
                              Icons.calendar_today_outlined,
                              '${date == null ? proposal.bookingDate : DateFormat('dd/MM/yyyy').format(date)} · Sân ${proposal.fieldName}',
                            ),
                            _DetailLine(
                              Icons.access_time_rounded,
                              '${proposal.timeRange} · ${proposal.durationMinutes} phút',
                            ),
                          ],
                        ),
                      ),
                      if (series != null)
                        RecurringBookingDetails(preview: series),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Tổng tiền', style: theme.textTheme.labelLarge),
                          Text(
                            '${NumberFormat.decimalPattern('vi').format(proposal.totalPrice)} đ',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      _DetailLine(
                        Icons.payments_outlined,
                        series == null
                            ? 'Trả sau tại sân'
                            : 'Trả sau tại sân theo từng buổi',
                      ),
                      if (pending) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: canConfirm
                                ? () => context
                                    .read<AssistantProvider>()
                                    .confirm(proposal)
                                : null,
                            child: confirming
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    series == null
                                        ? 'Xác nhận đặt'
                                        : 'Xác nhận cả chuỗi',
                                  ),
                          ),
                        ),
                        if (onVoiceConfirm != null)
                          Center(
                            child: TextButton.icon(
                              onPressed: canConfirm ? onVoiceConfirm : null,
                              icon: const Icon(Icons.mic_none_rounded, size: 18),
                              label: const Text('Xác nhận bằng giọng nói'),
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
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.icon, this.value);

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 15.5, color: AppColors.primaryDark),
          ),
          const SizedBox(width: 7),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
