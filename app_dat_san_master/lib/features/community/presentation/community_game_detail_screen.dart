import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/app_state_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../data/community_api.dart';
import 'community_screen.dart';

class CommunityGameDetailScreen extends StatefulWidget {
  const CommunityGameDetailScreen({
    super.key,
    required this.gameId,
    required this.api,
  });

  final int gameId;
  final CommunityApi api;

  @override
  State<CommunityGameDetailScreen> createState() =>
      _CommunityGameDetailScreenState();
}

class _CommunityGameDetailScreenState extends State<CommunityGameDetailScreen> {
  late Future<CommunityGame> _game = widget.api.detail(widget.gameId);
  bool _busy = false;

  void _reload() => setState(() {
    _game = widget.api.detail(widget.gameId);
  });

  Future<void> _act(CommunityGame game) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (game.host) {
        if (!await confirmCloseGame(context)) return;
        await widget.api.close(game.id);
      } else if (game.joined) {
        await widget.api.leave(game.id);
      } else {
        await widget.api.join(game.id);
      }
      if (mounted) _reload();
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException ? error.message : 'Không cập nhật được kèo',
            ),
          ),
        );
        _reload();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chi tiết kèo')),
    body: FutureBuilder<CommunityGame>(
      future: _game,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return AppErrorView(
            message: error is ApiException && error.isNotFound
                ? 'Kèo hiện không còn mở.'
                : 'Không tải được thông tin kèo.',
            onRetry: _reload,
          );
        }
        final game = snapshot.requireData;
        return ResponsiveCenter(
          maxWidth: 680,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              GameCard(game: game, busy: _busy, onAction: () => _act(game)),
              const SizedBox(height: 14),
              SurfaceCard(
                color: AppColors.primarySoft.withValues(alpha: 0.55),
                borderColor: AppColors.primaryLight,
                padding: const EdgeInsets.all(14),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 19,
                      color: AppColors.primaryDark,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kèo Xé vé được tạo từ khung giờ đã đặt thật trên hệ thống. Bạn có thể tham gia giữ chỗ hoặc rời kèo trước giờ bóng lăn.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.primaryDeep,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
