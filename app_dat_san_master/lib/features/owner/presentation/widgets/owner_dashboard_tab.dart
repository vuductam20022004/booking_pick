import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/owner_repository.dart';

class OwnerDashboardTab extends StatefulWidget {
  const OwnerDashboardTab({
    super.key,
    required this.repository,
    required this.onOpenBookings,
    required this.onOpenClubs,
  });

  final OwnerRepository repository;
  final VoidCallback onOpenBookings;
  final VoidCallback onOpenClubs;

  @override
  State<OwnerDashboardTab> createState() => _OwnerDashboardTabState();
}

class _OwnerDashboardTabState extends State<OwnerDashboardTab> {
  final _vnd = NumberFormat('#,###', 'vi_VN');
  final _quickCheckInCtrl = TextEditingController();

  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _quickCheckInCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.fetchDashboard();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Không tải được tổng quan Chủ sân.'; _loading = false; });
    }
  }

  Future<void> _quickCheckIn() async {
    final raw = _quickCheckInCtrl.text.trim().replaceFirst('#', '');
    final id = int.tryParse(raw);
    if (id == null || id <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhập mã đơn hợp lệ (ví dụ: 125).')),
      );
      return;
    }
    try {
      await widget.repository.checkInBooking(id);
      if (!mounted) return;
      _quickCheckInCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã check-in thành công đơn #$id!')),
      );
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Thử lại')),
          ],
        ),
      );
    }

    final d = _data ?? const {};
    final clubCount = (d['clubCount'] as num?)?.toInt() ?? 0;
    final todayBookings = (d['todayBookings'] as num?)?.toInt() ?? 0;
    final todayRevenue = (d['todayRevenue'] as num?)?.toInt() ?? 0;
    final monthRevenue = (d['monthRevenue'] as num?)?.toInt() ?? 0;
    final checkedInToday = (d['checkedInToday'] as num?)?.toInt() ?? 0;
    final pendingPayment = (d['pendingPaymentCount'] as num?)?.toInt() ?? 0;
    final avgRating = d['averageRating'];
    final totalReviews = (d['totalReviews'] as num?)?.toInt() ?? 0;
    final series = (d['revenueSeries'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final recent = (d['recentBookings'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              _KpiCard(
                title: 'Doanh thu hôm nay',
                value: '${_vnd.format(todayRevenue)}đ',
                subtitle: '$todayBookings đơn hôm nay ($checkedInToday đã check-in)',
                icon: Icons.payments_rounded,
                color: const Color(0xFF065F46),
              ),
              _KpiCard(
                title: 'Doanh thu tháng này',
                value: '${_vnd.format(monthRevenue)}đ',
                subtitle: '$pendingPayment đơn đang chờ thanh toán',
                icon: Icons.trending_up_rounded,
                color: const Color(0xFF1D4ED8),
              ),
              _KpiCard(
                title: 'Cơ sở đang quản lý',
                value: '$clubCount sân',
                subtitle: 'Bấm để quản lý sân & giá',
                icon: Icons.sports_tennis_rounded,
                color: const Color(0xFF7C3AED),
                onTap: widget.onOpenClubs,
              ),
              _KpiCard(
                title: 'Đánh giá trung bình',
                value: avgRating == null ? 'Chưa có' : '$avgRating ★',
                subtitle: '$totalReviews lượt đánh giá từ khách',
                icon: Icons.star_rounded,
                color: const Color(0xFFD97706),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Quick Check-in card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.qr_code_scanner_rounded, color: Color(0xFF065F46)),
                    SizedBox(width: 8),
                    Text(
                      'Check-in nhanh theo mã đơn',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _quickCheckInCtrl,
                        keyboardType: TextInputType.number,
                        onSubmitted: (_) => _quickCheckIn(),
                        decoration: const InputDecoration(
                          hintText: 'Nhập mã đơn (vd: 125 hoặc #125)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: _quickCheckIn,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF065F46),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                      label: const Text('Check-in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 7-day revenue bar chart
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Doanh thu 7 ngày gần nhất',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                ),
                const SizedBox(height: 16),
                _RevenueBarChart(series: series, vnd: _vnd),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Recent bookings
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Đơn đặt sân gần đây',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onOpenBookings,
                      child: const Text('Xem tất cả →'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (recent.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: Text('Chưa có đơn đặt nào.')),
                  )
                else
                  ...recent.take(8).map((b) {
                    final checkedIn = b['checkedIn'] == true;
                    final status = (b['bookingStatus'] ?? 'CONFIRMED').toString();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: checkedIn
                            ? AppColors.primarySoft
                            : const Color(0xFFE2E8F0),
                        child: Text(
                          '#${b['id']}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      title: Text(
                        '${b['clubName']} • ${b['customerName']}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      subtitle: Text(
                        'Ngày ${b['bookingDate']} • ${b['paymentMethod'] ?? 'LATER'} • $status',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${_vnd.format((b['totalPrice'] as num?)?.toInt() ?? 0)}đ',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF065F46),
                            ),
                          ),
                          Text(
                            checkedIn ? 'Đã check-in' : 'Chưa check-in',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: checkedIn ? AppColors.primary : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 248,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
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

class _RevenueBarChart extends StatelessWidget {
  const _RevenueBarChart({required this.series, required this.vnd});

  final List<Map<String, dynamic>> series;
  final NumberFormat vnd;

  @override
  Widget build(BuildContext context) {
    if (series.isEmpty) {
      return const Text('Chưa có dữ liệu 7 ngày.');
    }
    final maxRev = series
        .map((e) => (e['revenue'] as num?)?.toDouble() ?? 0)
        .fold<double>(1, (a, b) => a > b ? a : b);

    return SizedBox(
      height: 150,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: series.map((item) {
          final rev = (item['revenue'] as num?)?.toDouble() ?? 0;
          final cnt = (item['bookings'] as num?)?.toInt() ?? 0;
          final dateStr = (item['date'] ?? '').toString();
          final shortDate =
              dateStr.length >= 10 ? '${dateStr.substring(8, 10)}/${dateStr.substring(5, 7)}' : dateStr;
          final ratio = (rev / maxRev).clamp(0.05, 1.0);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    rev > 0 ? '${(rev / 1000).round()}k' : '0',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Tooltip(
                    message: '$shortDate: ${vnd.format(rev.round())}đ ($cnt đơn)',
                    child: Container(
                      height: 86 * ratio,
                      decoration: BoxDecoration(
                        color: rev > 0
                            ? const Color(0xFF059669)
                            : const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    shortDate,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
