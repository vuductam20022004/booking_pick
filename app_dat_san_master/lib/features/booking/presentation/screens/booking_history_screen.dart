import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/booking/presentation/providers/booking_history_provider.dart';
import 'package:app_dat_san_master/features/profile/presentation/providers/user_provider.dart';
import 'package:app_dat_san_master/features/review/presentation/screens/vote_quality_screen.dart';
import 'package:app_dat_san_master/shared/widgets/app_shimmer.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  bool _isLoading = true;
  List<dynamic> dataHistoryBooked = [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadData();
    });
  }

  Future<void> _loadData() async {
    final userProvider = context.read<UserProvider>();
    final historyProvider = context.read<BookingHistoryProvider>();

    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    await userProvider.fetchProfileUsers();
    final user = userProvider.profileUser;

    if (!mounted) return;

    if (user == null) {
      setState(() {
        _isLoading = false;
        _errorMessage = userProvider.errorMessage ??
            'Không lấy được thông tin tài khoản. Vui lòng đăng nhập lại.';
      });
      return;
    }

    await historyProvider.fetchBooked();
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _errorMessage = historyProvider.errorMessage;
      dataHistoryBooked = historyProvider.featuredBooked;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Lịch sử đặt sân')),
        body: ResponsiveCenter(
          maxWidth: 1060,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: 5,
            itemBuilder: (_, __) => const ListCardSkeleton(),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lịch sử đặt sân'),
          actions: [
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadData,
            ),
          ],
        ),
        body: Column(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: ResponsiveCenter(
                maxWidth: 1060,
                heightFactor: 1,
                child: const TabBar(
                  labelColor: AppColors.primaryDark,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  indicatorWeight: 3,
                  tabs: [
                    Tab(
                      icon: Icon(Icons.receipt_long_outlined, size: 19),
                      text: 'LS Đặt',
                    ),
                    Tab(
                      icon: Icon(Icons.emoji_events_outlined, size: 19),
                      text: 'Sự kiện',
                    ),
                    Tab(
                      icon: Icon(Icons.sports_tennis_outlined, size: 19),
                      text: 'Giao hữu',
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  if (_errorMessage != null)
                    AppErrorView(message: _errorMessage!, onRetry: _loadData)
                  else
                    RefreshIndicator(
                      onRefresh: _loadData,
                      child: BookingList(bookings: dataHistoryBooked),
                    ),
                  const AppEmptyView(
                    icon: Icons.event_outlined,
                    message: 'Chưa có sự kiện nào.',
                  ),
                  const AppEmptyView(
                    icon: Icons.groups_outlined,
                    message: 'Chưa có kèo giao hữu nào.',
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

class BookingList extends StatelessWidget {
  final List<dynamic> bookings;

  const BookingList({super.key, required this.bookings});

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return LayoutBuilder(
        builder: (context, constraints) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: constraints.maxHeight,
              child: const AppEmptyView(
                icon: Icons.event_busy,
                message:
                    'Bạn chưa đặt sân nào.\nHãy chọn một sân và đặt lịch nhé!',
              ),
            ),
          ],
        ),
      );
    }

    return ResponsiveCenter(
      maxWidth: 1060,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final twoColumns = constraints.maxWidth >= 880;
          if (twoColumns) {
            return GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 14,
                mainAxisExtent: 144,
              ),
              itemCount: bookings.length,
              itemBuilder: (context, index) =>
                  _buildItem(context, bookings[index]),
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            itemCount: bookings.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _buildItem(context, bookings[index]),
          );
        },
      ),
    );
  }

  Widget _buildItem(BuildContext context, dynamic raw) {
    final booking = raw as Map<String, dynamic>;
    final checkIn = (booking['trangThaiCheckIn'] as num?)?.toInt();
    final canReview = booking['canReview'] == true;
    return BookingCard(
      bookingDate: booking['bookingDate']?.toString() ?? 'Không rõ ngày',
      fieldId: booking['fieldId']?.toString() ?? '',
      timeStart: booking['timeStart']?.toString() ?? '',
      timeEnd: booking['timeEnd']?.toString() ?? '',
      tenSan: booking['tenSan']?.toString() ?? 'Không rõ tên sân',
      diaChiSan: booking['diaChiSan']?.toString() ?? '',
      checkInState: checkIn,
      paid: canReview || checkIn == 3,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VoteQualityScreen(bookingData: booking),
          ),
        );
      },
    );
  }
}

class BookingCard extends StatelessWidget {
  final String bookingDate;
  final String fieldId;
  final String timeStart;
  final String timeEnd;
  final String tenSan;
  final String diaChiSan;
  final int? checkInState;
  final bool paid;
  final VoidCallback? onTap;

  const BookingCard({
    super.key,
    required this.bookingDate,
    required this.fieldId,
    required this.timeStart,
    required this.timeEnd,
    required this.tenSan,
    required this.diaChiSan,
    this.checkInState,
    this.paid = false,
    this.onTap,
  });

  static String _shortTime(String value) =>
      value.length >= 5 ? value.substring(0, 5) : value;

  static String _formatDate(String value) {
    final parsed = DateTime.tryParse(value);
    return parsed == null ? value : DateFormat('dd/MM/yyyy').format(parsed);
  }

  (String, StatusTone) get _status => switch (checkInState) {
        -1 => ('Đã từ chối', StatusTone.danger),
        3 => ('Đã thanh toán MoMo', StatusTone.momo),
        1 => ('Đã xác nhận', StatusTone.success),
        0 => paid
            ? ('Đã thanh toán', StatusTone.success)
            : ('Chờ xác nhận', StatusTone.warning),
        _ => paid
            ? ('Đã thanh toán', StatusTone.success)
            : ('Đã đặt lịch', StatusTone.brand),
      };

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusTone) = _status;
    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tenSan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(label: statusLabel, tone: statusTone),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(bookingDate),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  '${fieldId.isEmpty ? 'Sân' : 'Sân $fieldId'} · ${_shortTime(timeStart)}–${_shortTime(timeEnd)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (diaChiSan.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.place_outlined,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    diaChiSan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
