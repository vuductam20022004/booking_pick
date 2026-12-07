import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/app_state_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../social/presentation/social_screen.dart';
import '../data/community_api.dart';
import 'community_game_detail_screen.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, this.api, this.embedded = false});

  final CommunityApi? api;
  final bool embedded;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late final _api = widget.api ?? CommunityApi();
  final _games = <CommunityGame>[];
  bool _mine = false;
  bool _loading = false;
  bool _hasMore = true;
  int _page = 0;
  int _revision = 0;
  String? _error;
  final _busy = <int>{};

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
        _hasMore = true;
        _games.clear();
      }
    });
    try {
      final page = await _api.games(mine: _mine, page: _page);
      if (!mounted || revision != _revision) return;
      setState(() {
        final shown = _games.map((game) => game.id).toSet();
        _games.addAll(page.where((game) => shown.add(game.id)));
        _page++;
        _hasMore = page.length == CommunityApi.pageSize;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Không tải được danh sách kèo';
      });
    }
  }

  Future<void> _act(CommunityGame game) async {
    if (game.host && !await confirmCloseGame(context)) return;
    if (!mounted || _busy.contains(game.id)) return;
    setState(() => _busy.add(game.id));
    try {
      if (game.host) {
        await _api.close(game.id);
      } else if (game.joined) {
        await _api.leave(game.id);
      } else {
        await _api.join(game.id);
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Không cập nhật được kèo',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busy.remove(game.id));
        await _load(reset: true);
      }
    }
  }

  Future<void> _openDetail(CommunityGame game) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityGameDetailScreen(
          gameId: game.id,
          api: _api,
        ),
      ),
    );
    if (mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.embedded
        ? null
        : AppBar(
            title: const Text('Cộng đồng'),
            actions: [
              IconButton(
                tooltip: 'Bạn bè và tin nhắn',
                icon: const Icon(Icons.people_outline_rounded),
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => const SocialScreen()),
                ),
              ),
            ],
          ),
    body: RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ResponsiveCenter(
        maxWidth: 880,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.explore_outlined, size: 17),
                  label: Text('Tất cả kèo'),
                ),
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.person_outline_rounded, size: 17),
                  label: Text('Kèo của tôi'),
                ),
              ],
              selected: {_mine},
              onSelectionChanged: (selection) {
                if (_mine == selection.single) return;
                setState(() => _mine = selection.single);
                _load(reset: true);
              },
            ),
            const SizedBox(height: 14),
            for (final game in _games)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GameCard(
                  game: game,
                  busy: _busy.contains(game.id),
                  onAction: () => _act(game),
                  onTap: () => _openDetail(game),
                ),
              ),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              AppErrorView(
                compact: true,
                message: _error!,
                onRetry: _load,
              )
            else if (_games.isEmpty)
              AppEmptyView(
                compact: true,
                icon: Icons.sports_tennis_outlined,
                message: _mine
                    ? 'Bạn có thể mở kèo từ lịch sử đặt sân hoặc tham gia một kèo.'
                    : 'Chưa có kèo sắp diễn ra.',
              )
            else if (_hasMore)
              Center(
                child: OutlinedButton(
                  onPressed: _load,
                  child: const Text('Xem thêm'),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.game,
    required this.busy,
    required this.onAction,
    this.onTap,
  });

  final CommunityGame game;
  final bool busy;
  final VoidCallback onAction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = DateFormat('dd/MM/yyyy').format(DateTime.parse(game.date));
    final start = game.start.substring(0, 5);
    final end = game.end.substring(0, 5);
    final openSeats = game.capacity - game.guests;

    final (String status, StatusTone statusTone) = game.closed
        ? ('Đã đóng', StatusTone.neutral)
        : !game.open
            ? ('Đã bắt đầu', StatusTone.warning)
            : openSeats == 0
                ? ('Hết chỗ', StatusTone.danger)
                : ('Còn $openSeats chỗ', StatusTone.brand);

    final action = game.host
        ? 'Đóng kèo'
        : game.joined
            ? 'Rời kèo'
            : 'Tham gia';
    final actionable =
        game.host ? game.open : game.joined || (game.open && openSeats > 0);

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.sports_tennis_rounded,
                  size: 20,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.courtName, style: theme.textTheme.titleMedium),
                    if (game.address.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        game.address,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(label: status, tone: statusTone),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14.5,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$day · $start – $end · ${game.field}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                if (game.organizer.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Chủ kèo · ${game.organizer}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (game.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              game.note,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ],
          if (game.joined || actionable) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (game.joined)
                  const StatusPill(
                    label: 'Đã tham gia',
                    tone: StatusTone.success,
                    icon: Icons.check_circle_outline_rounded,
                  ),
                const Spacer(),
                if (actionable)
                  game.host || game.joined
                      ? OutlinedButton(
                          onPressed: busy ? null : onAction,
                          child: Text(action),
                        )
                      : FilledButton(
                          onPressed: busy ? null : onAction,
                          child: Text(action),
                        ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

Future<bool> confirmCloseGame(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Đóng kèo?'),
        content: const Text('Kèo sẽ ngừng nhận thêm người.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Đóng kèo'),
          ),
        ],
      ),
    ) ??
    false;
