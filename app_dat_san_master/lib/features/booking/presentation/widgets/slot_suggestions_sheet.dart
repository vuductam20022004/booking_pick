import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/app_state_view.dart';
import '../../../../shared/widgets/responsive_layout.dart';

typedef SlotSuggestion =
    ({String field, int firstColumn, int slotCount, int price});

class SlotSuggestionsSheet extends StatefulWidget {
  const SlotSuggestionsSheet({
    super.key,
    required this.date,
    required this.times,
    required this.findSuggestions,
  });

  final DateTime date;
  final List<String> times;
  final List<SlotSuggestion> Function(
    int firstColumn,
    int slotCount,
    bool cheapestFirst,
  ) findSuggestions;

  @override
  State<SlotSuggestionsSheet> createState() => _SlotSuggestionsSheetState();
}

class _SlotSuggestionsSheetState extends State<SlotSuggestionsSheet> {
  int _slotCount = 2;
  int _firstColumn = 0;
  bool _cheapestFirst = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions = widget.findSuggestions(
      _firstColumn,
      _slotCount,
      _cheapestFirst,
    );
    final money = NumberFormat.decimalPattern('vi_VN');

    return FractionallySizedBox(
      heightFactor: 0.86,
      child: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    size: 20,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tìm giờ trống', style: theme.textTheme.titleLarge),
                      Text(
                        'Ngày ${DateFormat('dd/MM/yyyy').format(widget.date)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              color: AppColors.surfaceMuted,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Thời lượng chơi', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var count = 1; count <= 4; count++)
                        ChoiceChip(
                          label: Text('${count * 30} phút'),
                          selected: _slotCount == count,
                          onSelected: (_) => setState(() => _slotCount = count),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    value: _firstColumn,
                    isExpanded: true,
                    menuMaxHeight: 280,
                    decoration: const InputDecoration(
                      labelText: 'Bắt đầu từ',
                      fillColor: AppColors.surface,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('Bất kỳ giờ nào'),
                      ),
                      for (var column = 1;
                          column < widget.times.length - 1;
                          column++)
                        DropdownMenuItem(
                          value: column,
                          child: Text(widget.times[column]),
                        ),
                    ],
                    onChanged: (column) {
                      if (column != null) setState(() => _firstColumn = column);
                    },
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Sớm nhất'),
                        selected: !_cheapestFirst,
                        onSelected: (_) =>
                            setState(() => _cheapestFirst = false),
                      ),
                      ChoiceChip(
                        label: const Text('Giá thấp nhất'),
                        selected: _cheapestFirst,
                        onSelected: (_) =>
                            setState(() => _cheapestFirst = true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (suggestions.isEmpty)
              const AppEmptyView(
                compact: true,
                icon: Icons.event_busy_outlined,
                message:
                    'Chưa có giờ trống khớp. Hãy đổi thời lượng, giờ bắt đầu hoặc ngày.',
              )
            else ...[
              Text('Giá sân dự kiến', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              for (final suggestion in suggestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.schedule_rounded,
                          size: 20,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      // QUAN TRỌNG: giữ `title` là `Text` trực tiếp cho bài test.
                      title: Text(
                        '${widget.times[suggestion.firstColumn]} – '
                        '${widget.times[suggestion.firstColumn + suggestion.slotCount]}',
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        'Sân ${suggestion.field} · ${money.format(suggestion.price)} đ',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                      ),
                      onTap: () {
                        if (ModalRoute.of(context)?.isCurrent == true) {
                          Navigator.of(context).pop(suggestion);
                        }
                      },
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
