import 'package:flutter/material.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/owner_repository.dart';
import '../../data/owner_token_storage.dart';
import '../widgets/owner_addons_reviews_tab.dart';
import '../widgets/owner_bookings_tab.dart';
import '../widgets/owner_clubs_tab.dart';
import '../widgets/owner_dashboard_tab.dart';
import '../widgets/owner_pricing_tab.dart';
import 'owner_auth_screen.dart';

/// Khung giao diện quản trị tách biệt hoàn toàn cho Chủ sân (Desktop Sidebar + Mobile BottomNav).
class OwnerShellScreen extends StatefulWidget {
  const OwnerShellScreen({
    super.key,
    required this.session,
    this.repository,
  });

  final OwnerSession session;
  final OwnerRepository? repository;

  @override
  State<OwnerShellScreen> createState() => _OwnerShellScreenState();
}

class _OwnerShellScreenState extends State<OwnerShellScreen> {
  late final OwnerRepository _repo = widget.repository ?? OwnerRepository();
  int _index = 0;
  int? _focusedClubId;

  static const _navItems = <({IconData icon, String label})>[
    (icon: Icons.dashboard_rounded, label: 'Tổng quan'),
    (icon: Icons.receipt_long_rounded, label: 'Đơn & Check-in'),
    (icon: Icons.sports_tennis_rounded, label: 'Cơ sở sân'),
    (icon: Icons.price_change_rounded, label: 'Sân con & Giá'),
    (icon: Icons.storefront_rounded, label: 'Dịch vụ & Đánh giá'),
  ];

  void _openTabForClub(int tabIndex, int clubId) {
    setState(() {
      _focusedClubId = clubId;
      _index = tabIndex;
    });
  }

  Future<void> _logout() async {
    await _repo.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => OwnerAuthScreen(repository: _repo)),
      (_) => false,
    );
  }

  void _switchToCustomerApp() {
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Widget _buildCurrentPage() {
    return switch (_index) {
      0 => OwnerDashboardTab(
          repository: _repo,
          onOpenBookings: () => setState(() => _index = 1),
          onOpenClubs: () => setState(() => _index = 2),
        ),
      1 => OwnerBookingsTab(
          repository: _repo,
          initialClubId: _focusedClubId,
        ),
      2 => OwnerClubsTab(
          repository: _repo,
          onManagePricing: (clubId) => _openTabForClub(3, clubId),
          onManageAddons: (clubId) => _openTabForClub(4, clubId),
          onViewBookings: (clubId) => _openTabForClub(1, clubId),
        ),
      3 => OwnerPricingTab(
          repository: _repo,
          initialClubId: _focusedClubId,
        ),
      _ => OwnerAddonsReviewsTab(
          repository: _repo,
          initialClubId: _focusedClubId,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = AppBreakpoints.isDesktop(context);
    if (isDesktop) {
      return Scaffold(
        backgroundColor: const Color(0xFFF1F5F9),
        body: Row(
          children: [
            _buildDesktopSidebar(),
            Expanded(
              child: Column(
                children: [
                  _buildDesktopTopBar(),
                  Expanded(child: _buildCurrentPage()),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _navItems[_index].label,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              'Chủ sân: ${widget.session.fullName}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Về App khách',
            onPressed: _switchToCustomerApp,
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
          IconButton(
            tooltip: 'Đăng xuất Chủ sân',
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: _buildCurrentPage(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: _navItems
            .map(
              (item) => NavigationDestination(
                icon: Icon(item.icon),
                label: item.label.split(' ').first,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    return Container(
      width: 260,
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.pickleLime.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: AppColors.pickleLime,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OWNER PORTAL',
                      style: TextStyle(
                        color: AppColors.pickleLime,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                    Text(
                      'Quản trị Chủ sân',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ...List.generate(_navItems.length, (i) {
            final item = _navItems[i];
            final active = i == _index;
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: active
                    ? const Color(0xFF065F46)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _index = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          item.icon,
                          size: 20,
                          color: active ? AppColors.pickleLime : Colors.white70,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              color: active ? Colors.white : Colors.white70,
                              fontWeight:
                                  active ? FontWeight.w700 : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.session.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.session.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _switchToCustomerApp,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                          side: const BorderSide(color: Colors.white24),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('App khách', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Đăng xuất',
                      onPressed: _logout,
                      icon: const Icon(Icons.logout_rounded, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTopBar() {
    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Text(
            _navItems[_index].label,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.verified_user_rounded, size: 15, color: AppColors.primary),
                const SizedBox(width: 6),
                Text(
                  'Chế độ Chủ sân • ID #${widget.session.id}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
