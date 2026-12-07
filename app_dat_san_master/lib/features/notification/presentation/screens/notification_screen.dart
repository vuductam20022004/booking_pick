import 'package:flutter/material.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/core/storage/token_storage.dart';
import 'package:app_dat_san_master/features/notification/data/notification_repository.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class NotificationScreen extends StatefulWidget {
  final NotificationRepository? repository;

  const NotificationScreen({super.key, this.repository});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final NotificationRepository _repository;

  List<AppNotification> _items = const [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _repository = widget.repository ?? NotificationRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final loggedIn = await TokenStorage.hasValidToken();
    if (!mounted) return;
    if (!loggedIn) {
      setState(() {
        _items = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _repository.fetchAll();
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Không thể tải thông báo. Kéo xuống để thử lại.';
      });
    }
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.read) return;
    setState(() {
      _items = _items
          .map((e) => e.id == item.id ? e.copyWith(read: true) : e)
          .toList();
    });
    try {
      await _repository.markAsRead(item.id);
    } catch (_) {
      // Giữ trạng thái lạc quan, đồng bộ lại ở lần kéo refresh sau.
    }
  }

  Future<void> _markAllRead() async {
    final hasUnread = _items.any((e) => !e.read);
    if (!hasUnread) return;
    setState(() {
      _items = _items.map((e) => e.copyWith(read: true)).toList();
    });
    try {
      await _repository.markAllAsRead();
    } catch (_) {
      // Bỏ qua lỗi mạng tạm thời.
    }
  }

  List<AppNotification> _filterForTab(int tabIndex) {
    return _items.where((item) {
      final upper = item.type.toUpperCase();
      final isBooking =
          upper.contains('BOOKING') || upper.contains('PAYMENT');
      final isPromo = upper.contains('PROMO') || upper.contains('VOUCHER');
      if (tabIndex == 0) return isBooking;
      if (tabIndex == 1) return isPromo;
      return !isBooking && !isPromo;
    }).toList();
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final d = dt.toLocal();
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '$hh:$min • $dd/$mm/${d.year}';
  }

  Widget _buildTabList({
    required List<AppNotification> items,
    required IconData emptyIcon,
    required String emptyMessage,
  }) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return AppErrorView(message: _error!, onRetry: _load);
    }
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: 360,
              child: AppEmptyView(icon: emptyIcon, message: emptyMessage),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final item = items[index];
          final isPayment = item.type.toUpperCase().contains('PAYMENT');
          return Material(
            color: item.read ? Colors.white : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _markRead(item),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: item.read
                        ? AppColors.border
                        : AppColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isPayment
                            ? AppColors.accentSoft
                            : AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        isPayment
                            ? Icons.payments_outlined
                            : Icons.event_available_outlined,
                        color: isPayment
                            ? AppColors.accent
                            : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontWeight: item.read
                                        ? FontWeight.w600
                                        : FontWeight.w700,
                                    color: AppColors.textPrimary,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              if (!item.read)
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.message,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                          if (item.createdAt != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              _formatTime(item.createdAt),
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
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
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((e) => !e.read);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text(
                'Đọc tất cả',
                style: TextStyle(color: Colors.white),
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: const [
            Tab(text: 'Đặt sân'),
            Tab(text: 'Ưu đãi'),
            Tab(text: 'Khác'),
          ],
        ),
      ),
      body: ResponsiveCenter(
        maxWidth: 760,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildTabList(
              items: _filterForTab(0),
              emptyIcon: Icons.event_available_outlined,
              emptyMessage: 'Không có thông báo đặt sân nào!',
            ),
            _buildTabList(
              items: _filterForTab(1),
              emptyIcon: Icons.local_offer_outlined,
              emptyMessage: 'Không có thông báo ưu đãi!',
            ),
            _buildTabList(
              items: _filterForTab(2),
              emptyIcon: Icons.notifications_none_rounded,
              emptyMessage: 'Không có thông báo khác!',
            ),
          ],
        ),
      ),
    );
  }
}
