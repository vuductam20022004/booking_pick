import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../data/group_api.dart';
import 'group_chat.dart';
import 'group_members_screen.dart';

class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key, required this.group, required this.api});

  final CommunityGroup group;
  final GroupApi api;

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  CommunityGroup? _group;
  bool _loading = true, _acting = false;
  String? _error;
  int _loadRevision = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final revision = ++_loadRevision;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final group = await widget.api.detail(widget.group.id);
      if (mounted && revision == _loadRevision) setState(() => _group = group);
    } on Exception catch (error) {
      if (mounted && revision == _loadRevision) {
        setState(() {
          _group = null;
          _error =
              error is ApiException ? error.message : 'Không tải được nhóm';
        });
      }
    } finally {
      if (mounted && revision == _loadRevision) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _enter(Future<CommunityGroup> Function() action) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      final group = await action();
      if (mounted) setState(() => _group = group);
    } on Exception catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _exit({required bool decline}) async {
    if (_acting) return;
    if (!decline) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Rời nhóm?'),
          content: const Text(
            'Bạn sẽ mất quyền đọc và gửi tin trong nhóm.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Ở lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Rời nhóm'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    setState(() => _acting = true);
    try {
      if (decline) {
        await widget.api.decline(widget.group.id);
      } else {
        await widget.api.leave(widget.group.id);
      }
      if (mounted) Navigator.pop(context);
    } on Exception catch (error) {
      if (mounted) _showError(error);
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<void> _members(CommunityGroup group) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupMembersScreen(group: group, api: widget.api),
      ),
    );
    if (mounted) await _load();
  }

  void _accessLost() => setState(() {
    _loadRevision++;
    _group = null;
    _loading = false;
    _error = 'Bạn hiện không có quyền vào phòng chat này.';
  });

  void _showError(Exception error) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Không cập nhật được nhóm',
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final group = _group;
    return Scaffold(
      appBar: AppBar(
        centerTitle: group?.joined == true ? false : null,
        titleSpacing: group?.joined == true ? 4 : null,
        toolbarHeight: group?.joined == true ? 64 : null,
        title: group != null && group.joined
            ? ConversationTitle(
                name: group.name,
                subtitle: '${group.memberCount} thành viên',
                icon: Icons.groups_outlined,
              )
            : const Text('Thông tin nhóm'),
        actions: [
          if (group != null && group.joined) ...[
            IconButton(
              tooltip: 'Thành viên',
              icon: const Icon(Icons.people_outline_rounded),
              onPressed: _loading ? null : () => _members(group),
            ),
            if (!group.owner)
              PopupMenuButton<bool>(
                tooltip: 'Tùy chọn nhóm',
                enabled: !_acting,
                onSelected: (_) => _exit(decline: false),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: true, child: Text('Rời nhóm')),
                ],
              ),
          ],
        ],
      ),
      body: SafeArea(
        child: group == null
            ? (_loading
                ? const Center(child: CircularProgressIndicator())
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: SurfaceCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: const BoxDecoration(
                                  color: AppColors.errorSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.lock_outline_rounded,
                                  color: AppColors.error,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _error ?? 'Không tìm thấy nhóm',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _load,
                                child: const Text('Tải lại'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ))
            : group.joined
                ? GroupChat(
                    group: group,
                    api: widget.api,
                    onAccessLost: _accessLost,
                  )
                : ResponsiveCenter(
                    maxWidth: 620,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        SurfaceCard(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ConversationAvatar(
                                    name: group.name,
                                    radius: 26,
                                    foreground: AppColors.primaryDark,
                                    background: AppColors.primarySoft,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          group.name,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall,
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            StatusPill(
                                              label: group.visibility.label,
                                              tone: StatusTone.brand,
                                            ),
                                            StatusPill(
                                              label:
                                                  '${group.memberCount} thành viên',
                                              tone: StatusTone.neutral,
                                            ),
                                            if (group.region.isNotEmpty)
                                              StatusPill(
                                                label: group.region,
                                                tone: StatusTone.info,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (group.description.isNotEmpty) ...[
                                const Divider(height: 28),
                                Text(
                                  group.description,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    color: AppColors.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 22),
                              if (group.invited) ...[
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _acting
                                        ? null
                                        : () => _enter(
                                              () => widget.api.accept(group.id),
                                            ),
                                    child: const Text('Chấp nhận lời mời'),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton(
                                    onPressed: _acting
                                        ? null
                                        : () => _exit(decline: true),
                                    child: const Text('Từ chối'),
                                  ),
                                ),
                              ] else if (group.canJoin)
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _acting
                                        ? null
                                        : () => _enter(
                                              () => widget.api.join(group.id),
                                            ),
                                    child: const Text('Tham gia'),
                                  ),
                                )
                              else
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    'Bạn cần lời mời để vào nhóm.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
