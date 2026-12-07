import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../shared/widgets/app_state_view.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../booking/data/booking_history_repository.dart';
import '../../../booking/presentation/screens/booking_screen.dart';
import '../../../community/data/community_api.dart';
import '../../../community/data/group_api.dart';
import '../../../community/presentation/community_game_detail_screen.dart';
import '../../../community/presentation/community_hub_screen.dart';
import '../../../community/presentation/group_directory.dart';
import '../../../community/presentation/group_screen.dart';
import '../../../court/data/court_repository.dart';
import '../../../court/presentation/screens/all_courts_screen.dart';
import '../../../court/presentation/screens/court_directory_map_screen.dart';
import '../../../court/presentation/widgets/court_card.dart';
import '../../../review/presentation/screens/vote_quality_screen.dart';
import '../../../social/presentation/social_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.courts,
    this.history,
    this.games,
    this.groups,
  });

  final CourtRepository? courts;
  final BookingHistoryRepository? history;
  final CommunityApi? games;
  final GroupApi? groups;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _courts = widget.courts ?? CourtRepository();
  late final _history = widget.history ?? BookingHistoryRepository();
  late final _games = widget.games ?? CommunityApi();
  late final _groups = widget.groups ?? GroupApi();
  final _search = TextEditingController();

  late Future<List<dynamic>> _courtFeed, _bookings;
  late Future<List<CommunityGame>> _gameFeed;
  late Future<({GroupScope scope, List<CommunityGroup> groups})> _groupFeed;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    _courtFeed = _courts.fetchCourts();
    _bookings = _history.fetchHistory();
    _gameFeed = _games.availableGames();
    _groupFeed = _homeGroups();
  }

  Future<({GroupScope scope, List<CommunityGroup> groups})>
  _homeGroups() async {
    final mine = await _groups.groups(GroupScope.mine);
    if (mine.isNotEmpty) return (scope: GroupScope.mine, groups: mine);
    final discover = await _groups.groups(GroupScope.discover);
    return (scope: GroupScope.discover, groups: discover);
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await Future.wait([_courtFeed, _bookings, _gameFeed, _groupFeed]);
    } on Exception {
      // Each section renders its own loading or retry state.
    }
  }

  Future<void> _open(Widget screen, {VoidCallback? onReturn}) async {
    FocusScope.of(context).unfocus();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) onReturn?.call();
  }

  void _findCourts() =>
      _open(AllCourtsScreen(initialQuery: _search.text.trim()));

  void _reloadBookings() => setState(() {
    _bookings = _history.fetchHistory();
  });

  void _reloadCourts() => setState(() {
    _courtFeed = _courts.fetchCourts();
  });

  void _reloadGames() => setState(() {
    _gameFeed = _games.availableGames();
  });

  void _reloadGroups() => setState(() {
    _groupFeed = _homeGroups();
  });

  void _openGames() => _open(
    CommunityHubScreen(showGames: true, groupApi: _groups, gameApi: _games),
    onReturn: _reloadGames,
  );

  void _openGroups([GroupScope scope = GroupScope.discover]) => _open(
    CommunityHubScreen(scope: scope, groupApi: _groups, gameApi: _games),
    onReturn: _reloadGroups,
  );

  Widget _buildHero(BuildContext context) {
    final isDesktop = AppBreakpoints.isDesktop(context);
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            AppAssets.pickleballHero,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, __, ___) => Image.asset(
              AppAssets.background,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xE8043830),
                  Color(0xCC065449),
                  Color(0xD90B7A6B),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: ResponsiveCenter(
            maxWidth: 1140,
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 28 : 16,
              isDesktop ? 20 : 12,
              isDesktop ? 28 : 16,
              isDesktop ? 26 : 18,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Image.asset(
                        AppAssets.logo,
                        height: 30,
                        semanticLabel: 'Đặt sân',
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Bạn bè và tin nhắn',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _open(const SocialScreen()),
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                    ),
                    const SizedBox(width: 8),
                    const _HomeFlag(
                      asset: AppAssets.flagVietnam,
                      label: 'Cờ Việt Nam',
                    ),
                    const SizedBox(width: 6),
                    const _HomeFlag(
                      asset: AppAssets.flagUnitedKingdom,
                      label: 'Cờ Vương quốc Anh',
                    ),
                  ],
                ),
                SizedBox(height: isDesktop ? 22 : 14),
                Text(
                  'Sẵn sàng lên sân hôm nay?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isDesktop ? 28 : 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tìm sân Pickleball gần bạn, đặt khung giờ đẹp hoặc ghép kèo Xé vé.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: isDesktop ? 14.5 : 13,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: AppColors.cardShadow,
                        ),
                        child: TextField(
                          controller: _search,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _findCourts(),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Tìm sân theo tên hoặc khu vực...',
                            filled: true,
                            fillColor: Colors.transparent,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppColors.pickleLime,
                                width: 1.5,
                              ),
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: AppColors.primaryDark,
                            ),
                            suffixIcon: IconButton(
                              tooltip: 'Tìm sân',
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 20,
                                color: AppColors.primary,
                              ),
                              onPressed: _findCourts,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Sân gần tôi',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryDark,
                        minimumSize: const Size(46, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: () => _open(const AllCourtsScreen(nearby: true)),
                      icon: const Icon(Icons.my_location_rounded, size: 20),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Bản đồ sân',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryDark,
                        minimumSize: const Size(46, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: () =>
                          _open(CourtDirectoryMapScreen(repository: _courts)),
                      icon: const Icon(Icons.map_outlined, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Shortcut(
                        label: 'Đặt sân',
                        icon: Icons.calendar_month_rounded,
                        primary: true,
                        onTap: () =>
                            _open(const BookingScreen(), onReturn: _reloadBookings),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Shortcut(
                        label: 'Tìm kèo',
                        icon: Icons.sports_tennis_rounded,
                        onTap: _openGames,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Shortcut(
                        label: 'Nhóm cộng đồng',
                        icon: Icons.groups_rounded,
                        onTap: _openGroups,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGamesSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _SectionTitle(
        title: 'Kèo còn chỗ',
        icon: Icons.sports_tennis_rounded,
        onOpen: _openGames,
      ),
      _HomeContent<List<CommunityGame>>(
        future: _gameFeed,
        onRetry: _reloadGames,
        error: 'Không tải được kèo.',
        builder: (items) {
          if (items.isEmpty) {
            return const _EmptyCaption('Chưa có kèo đang nhận người.');
          }
          return Column(
            children: [
              for (final game in items.take(3))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SurfaceCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => _open(
                      CommunityGameDetailScreen(
                        gameId: game.id,
                        api: _games,
                      ),
                      onReturn: _reloadGames,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.sports_tennis_rounded,
                            color: AppColors.primaryDark,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                game.courtName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_day(game.date)} · ${_time(game.start)}–${_time(game.end)}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: 'Còn ${game.capacity - game.guests} chỗ',
                          tone: StatusTone.brand,
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _buildGroupsSection() =>
      _HomeContent<({GroupScope scope, List<CommunityGroup> groups})>(
        future: _groupFeed,
        onRetry: _reloadGroups,
        error: 'Không tải được nhóm cộng đồng.',
        builder: (data) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionTitle(
              title: data.scope == GroupScope.mine
                  ? 'Nhóm của bạn'
                  : 'Khám phá nhóm',
              icon: Icons.groups_rounded,
              onOpen: () => _openGroups(data.scope),
            ),
            if (data.groups.isEmpty)
              const _EmptyCaption(
                'Tạo nhóm hoặc khám phá các nhóm công khai.',
              )
            else
              for (final group in data.groups.take(3))
                GroupTile(
                  group: group,
                  onTap: () => _open(
                    GroupScreen(group: group, api: _groups),
                    onReturn: _reloadGroups,
                  ),
                ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDesktop = AppBreakpoints.isDesktop(context);
    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: RefreshIndicator(
          edgeOffset: MediaQuery.paddingOf(context).top,
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHero(context)),
              SliverToBoxAdapter(
                child: ResponsiveCenter(
                  maxWidth: 1140,
                  padding: EdgeInsets.fromLTRB(
                    isDesktop ? 28 : 16,
                    20,
                    isDesktop ? 28 : 16,
                    96,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HomeContent<List<dynamic>>(
                        future: _bookings,
                        onRetry: _reloadBookings,
                        error: 'Không tải được lịch đặt sân.',
                        builder: (rows) {
                          final booking = nextBooking(rows, DateTime.now());
                          if (booking == null) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _SectionTitle(
                                title: 'Lịch sắp tới',
                                icon: Icons.event_available_rounded,
                              ),
                              SurfaceCard(
                                color: AppColors.primarySoft,
                                borderColor: AppColors.primaryLight,
                                onTap: () => _open(
                                  VoteQualityScreen(bookingData: booking),
                                  onReturn: _reloadBookings,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.event_available_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            booking['tenSan']?.toString() ??
                                                'Sân đã đặt',
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primaryDeep,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${_day(booking['bookingDate'].toString())} · '
                                            '${_time(booking['timeStart'].toString())}–${_time(booking['timeEnd']?.toString() ?? '')}',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.primaryDark,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                            ],
                          );
                        },
                      ),
                      _SectionTitle(
                        title: 'Khám phá sân',
                        icon: Icons.explore_outlined,
                        onOpen: _findCourts,
                      ),
                      _HomeContent<List<dynamic>>(
                        future: _courtFeed,
                        onRetry: _reloadCourts,
                        error: 'Không tải được danh sách sân.',
                        builder: (rows) {
                          final cards = rows
                              .whereType<Map<String, dynamic>>()
                              .take(8)
                              .toList();
                          if (cards.isEmpty) {
                            return const _EmptyCaption(
                              'Chưa có sân để hiển thị.',
                            );
                          }
                          final cardWidth = isDesktop ? 276.0 : 236.0;
                          return SizedBox(
                            height: 174 +
                                MediaQuery.textScalerOf(context).scale(46),
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              itemCount: cards.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 14),
                              itemBuilder: (_, index) => SizedBox(
                                width: cardWidth,
                                child: CourtCard(
                                  court: cards[index],
                                  compact: true,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 26),
                      if (isDesktop)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildGamesSection()),
                            const SizedBox(width: 24),
                            Expanded(child: _buildGroupsSection()),
                          ],
                        )
                      else ...[
                        _buildGamesSection(),
                        const SizedBox(height: 20),
                        _buildGroupsSection(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Map<String, dynamic>? nextBooking(List<dynamic> rows, DateTime now) {
  Map<String, dynamic>? result;
  DateTime? nearest;
  for (final row in rows.whereType<Map<String, dynamic>>()) {
    if (row['trangThaiCheckIn'] == -1) continue;
    final start = DateTime.tryParse(
      "${row['bookingDate']}T${row['timeStart']}+07:00",
    );
    if (start == null ||
        !start.isAfter(now) ||
        (nearest != null && !start.isBefore(nearest))) {
      continue;
    }
    nearest = start;
    result = row;
  }
  return result;
}

String _day(String date) {
  final parsed = DateTime.tryParse(date);
  return parsed == null ? date : DateFormat('dd/MM').format(parsed);
}

String _time(String time) => time.length > 5 ? time.substring(0, 5) : time;

class _HomeFlag extends StatelessWidget {
  const _HomeFlag({required this.asset, required this.label});

  final String asset;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 27,
    padding: const EdgeInsets.all(3.5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white38),
    ),
    child: Image.asset(asset, fit: BoxFit.contain, semanticLabel: label),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.icon, this.onOpen});

  final String title;
  final IconData? icon;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 19, color: AppColors.primaryDark),
          const SizedBox(width: 7),
        ],
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (onOpen != null)
          TextButton.icon(
            onPressed: onOpen,
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 12),
            label: const Text('Xem tất cả'),
          )
        else
          const SizedBox(height: 36),
      ],
    ),
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final bg = primary
        ? AppColors.pickleLime
        : Colors.white.withValues(alpha: 0.14);
    final fg = primary ? AppColors.primaryDeep : Colors.white;
    final borderColor = primary
        ? AppColors.pickleLime
        : Colors.white.withValues(alpha: 0.24);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 22),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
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

class _HomeContent<T> extends StatelessWidget {
  const _HomeContent({
    required this.future,
    required this.builder,
    required this.error,
    required this.onRetry,
  });

  final Future<T> future;
  final Widget Function(T) builder;
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(),
        );
      }
      if (snapshot.hasError) {
        return AppErrorView(message: error, compact: true, onRetry: onRetry);
      }
      return builder(snapshot.requireData);
    },
  );
}

class _EmptyCaption extends StatelessWidget {
  const _EmptyCaption(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    color: AppColors.surfaceMuted,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
    child: Row(
      children: [
        const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}
