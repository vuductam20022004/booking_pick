import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/booking_repository.dart';
import '../../data/models/booking_services.dart';

class BookedAddonsPanel extends StatefulWidget {
  const BookedAddonsPanel({super.key, required this.bookingId});

  final int bookingId;

  @override
  State<BookedAddonsPanel> createState() => _BookedAddonsPanelState();
}

class _BookedAddonsPanelState extends State<BookedAddonsPanel> {
  final _booking = BookingRepository();
  final _money = NumberFormat.decimalPattern('vi_VN');
  late Future<List<BookedAddon>> _items = _booking.bookedServices(
    widget.bookingId,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<List<BookedAddon>>(
    future: _items,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(),
        );
      }
      if (snapshot.hasError) {
        return Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => setState(
              () => _items = _booking.bookedServices(widget.bookingId),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Tải lại dịch vụ đã đặt'),
          ),
        );
      }
      final items = snapshot.data!;
      if (items.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      size: 18,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Dịch vụ đã đặt',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              '${items[i].quantity} ${items[i].unit} × ${_money.format(items[i].unitPrice)} đ',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${_money.format(items[i].lineTotal)} đ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
