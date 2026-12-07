import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/app_state_view.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/court_price_repository.dart';
import '../../data/models/price_range.dart';

class CourtPriceScreen extends StatefulWidget {
  const CourtPriceScreen({
    super.key,
    required this.id,
    this.courtName,
    this.repository,
  });

  final int id;
  final String? courtName;
  final CourtPriceRepository? repository;

  @override
  State<CourtPriceScreen> createState() => _CourtPriceScreenState();
}

class _CourtPriceScreenState extends State<CourtPriceScreen> {
  final _money = NumberFormat.decimalPattern('vi_VN');
  late Future<Map<String, List<PriceRange>>> _prices = _fetchPrices();
  String? _field;

  @override
  void didUpdateWidget(covariant CourtPriceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.repository != widget.repository) {
      _field = null;
      _prices = _fetchPrices();
    }
  }

  Future<Map<String, List<PriceRange>>> _fetchPrices() async {
    final repository = widget.repository ?? CourtPriceRepository();
    final groups = <String, List<PriceRange>>{};
    for (final row in await repository.fetchPrices(widget.id)) {
      if (row is! Map<String, dynamic> || row['price'] is! num) continue;
      final band = PriceRange.fromJson(row);
      final field = band.nameField.trim();
      if (field.isEmpty || band.timeRange.trim().isEmpty) continue;
      groups.putIfAbsent(field, () => []).add(band);
    }
    for (final bands in groups.values) {
      bands.sort((a, b) => a.timeRange.trim().compareTo(b.timeRange.trim()));
    }
    return groups;
  }

  void _reload() => setState(() {
    _field = null;
    _prices = _fetchPrices();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bảng giá sân')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: FutureBuilder<Map<String, List<PriceRange>>>(
              future: _prices,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  final error = snapshot.error;
                  return AppErrorView(
                    message:
                        error is ApiException
                            ? error.message
                            : 'Không tải được bảng giá sân.',
                    onRetry: _reload,
                  );
                }
                final groups = snapshot.data!;
                if (groups.isEmpty) {
                  return const AppEmptyView(
                    icon: Icons.receipt_long_outlined,
                    message: 'Sân chưa công bố bảng giá.',
                  );
                }
                return _priceList(context, groups);
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _priceList(
    BuildContext context,
    Map<String, List<PriceRange>> groups,
  ) {
    final theme = Theme.of(context);
    final venue = widget.courtName?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primaryDeep, AppColors.primary],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppColors.cardShadow,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (venue.isNotEmpty)
                      Text(
                        venue,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      'Đơn giá mỗi 30 phút',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (groups.length > 1) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Tất cả'),
                selected: _field == null,
                onSelected: (_) => setState(() => _field = null),
              ),
              for (final field in groups.keys)
                ChoiceChip(
                  label: Text(field),
                  selected: _field == field,
                  onSelected: (_) => setState(() => _field = field),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        for (final entry in groups.entries)
          if (_field == null || _field == entry.key)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Sân ${entry.key}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final band in entry.value) ...[
                      const Divider(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                band.timeRange.replaceAll(
                                  RegExp(r'\s*-\s*'),
                                  ' – ',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                '${_money.format(band.price)} đ',
                                textAlign: TextAlign.right,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
