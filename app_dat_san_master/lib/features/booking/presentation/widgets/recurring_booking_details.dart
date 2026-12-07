import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/models/recurring_booking.dart';

class RecurringBookingDetails extends StatelessWidget {
  const RecurringBookingDetails({
    super.key,
    required this.preview,
    this.expanded = false,
  });

  final RecurringBookingPreview preview;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat.decimalPattern('vi');
    final hasConflicts = preview.conflicts.isNotEmpty;

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: expanded || hasConflicts,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 6),
        leading: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: hasConflicts ? AppColors.warningSoft : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            Icons.event_repeat_rounded,
            size: 19,
            color: hasConflicts ? const Color(0xFF92400E) : AppColors.primaryDark,
          ),
        ),
        title: Text(
          '${preview.occurrences.length} buổi hằng tuần',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
          ),
        ),
        subtitle: hasConflicts
            ? Text(
                '${preview.conflicts.length} buổi đã bận',
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              )
            : null,
        children: [
          for (final day in preview.occurrences)
            Builder(
              builder: (context) {
                final busy = preview.conflicts.contains(day.date);
                return Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: busy ? AppColors.errorSoft : AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: busy ? const Color(0xFFFECACA) : AppColors.border,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        busy
                            ? Icons.event_busy_rounded
                            : Icons.event_available_rounded,
                        color: busy ? AppColors.error : AppColors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          DateFormat('dd/MM/yyyy').format(
                            DateTime.parse(day.date),
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      busy
                          ? const StatusPill(
                              label: 'Đã bận',
                              tone: StatusTone.danger,
                            )
                          : Text(
                              '${money.format(day.totalPrice)} đ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppColors.primaryDark,
                              ),
                            ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
