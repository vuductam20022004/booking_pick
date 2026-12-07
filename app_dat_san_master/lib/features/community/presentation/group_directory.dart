import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/app_state_view.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../data/group_api.dart';
import 'group_screen.dart';

class GroupDirectory extends StatefulWidget {
  const GroupDirectory({
    super.key,
    required this.api,
    this.initialScope = GroupScope.discover,
  });

  final GroupApi api;
  final GroupScope initialScope;

  @override
  State<GroupDirectory> createState() => _GroupDirectoryState();
}

class _GroupDirectoryState extends State<GroupDirectory> {
  late GroupScope _scope;
  final _search = TextEditingController();
  final _groups = <CommunityGroup>[];
  String _query = '';
  int _page = 0;
  int _request = 0;
  bool _loading = false;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _groups.clear();
        _page = 0;
        _more = false;
      }
    });
    try {
      final batch = await widget.api.groups(
        _scope,
        query: _scope == GroupScope.discover ? _query : '',
        page: _page,
      );
      if (!mounted || request != _request) return;
      setState(() {
        final ids = _groups.map((group) => group.id).toSet();
        _groups.addAll(batch.where((group) => ids.add(group.id)));
        _more = batch.length == GroupApi.pageSize;
        _page++;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error is ApiException ? error.message : 'Không tải được nhóm';
        _loading = false;
      });
    }
  }

  Future<void> _open(CommunityGroup group) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupScreen(group: group, api: widget.api),
      ),
    );
    if (mounted) await _load(reset: true);
  }

  Future<void> _create() async {
    final group = await showDialog<CommunityGroup>(
      context: context,
      builder: (_) => _CreateGroupDialog(api: widget.api),
    );
    if (mounted && group != null) await _open(group);
  }

  void _searchGroups() {
    FocusScope.of(context).unfocus();
    _query = _search.text.trim();
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _load(reset: true),
    child: ResponsiveCenter(
      maxWidth: 880,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final scope in GroupScope.values)
                      ChoiceChip(
                        label: Text(scope.label),
                        selected: _scope == scope,
                        onSelected: (_) {
                          if (_scope == scope) return;
                          setState(() => _scope = scope);
                          _load(reset: true);
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primarySoft,
                  foregroundColor: AppColors.primaryDark,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                onPressed: _create,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tạo nhóm'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_scope == GroupScope.discover) ...[
            TextField(
              controller: _search,
              maxLength: 80,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Tìm tên nhóm hoặc khu vực',
                counterText: '',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Tìm nhóm',
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: _searchGroups,
                ),
              ),
              onSubmitted: (_) => _searchGroups(),
            ),
            const SizedBox(height: 14),
          ],
          for (final group in _groups)
            GroupTile(group: group, onTap: () => _open(group)),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            AppErrorView(
              compact: true,
              message: _error!,
              onRetry: _load,
            )
          else if (_groups.isEmpty)
            AppEmptyView(
              compact: true,
              icon: Icons.groups_outlined,
              message: switch (_scope) {
                GroupScope.discover => 'Chưa có nhóm công khai phù hợp.',
                GroupScope.mine =>
                  'Bạn có thể tìm nhóm trong Khám phá hoặc tạo nhóm mới.',
                GroupScope.invites => 'Bạn chưa có lời mời vào nhóm.',
              },
            )
          else if (_more)
            Center(
              child: OutlinedButton(
                onPressed: _load,
                child: const Text('Xem thêm'),
              ),
            ),
        ],
      ),
    ),
  );
}

class GroupTile extends StatelessWidget {
  const GroupTile({super.key, required this.group, required this.onTap});

  final CommunityGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isPrivate = group.visibility == GroupVisibility.privateGroup;
    final meta = [
      if (group.region.isNotEmpty) group.region,
      '${group.memberCount} thành viên',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            ConversationAvatar(
              name: group.name,
              radius: 21,
              icon: isPrivate ? Icons.lock_outline_rounded : null,
              foreground: AppColors.primaryDark,
              background: AppColors.primarySoft,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (group.invited) ...[
              const SizedBox(width: 8),
              const StatusPill(label: 'Được mời', tone: StatusTone.warning),
            ],
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog({required this.api});
  final GroupApi api;

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _region = TextEditingController();
  GroupVisibility _visibility = GroupVisibility.publicGroup;
  ({
    String name,
    String description,
    String region,
    GroupVisibility visibility,
  })? _lastDraft;
  String? _requestId;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _region.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final draft = (
      name: _name.text.trim(),
      description: _description.text.trim(),
      region: _region.text.trim(),
      visibility: _visibility,
    );
    if (draft.name.isEmpty ||
        draft.name.length > 80 ||
        draft.description.length > 300 ||
        draft.region.length > 80) {
      setState(() => _error = 'Nhập tên nhóm và kiểm tra độ dài các trường.');
      return;
    }
    if (_lastDraft != draft) {
      _lastDraft = draft;
      _requestId = const Uuid().v4();
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final group = await widget.api.create(
        clientId: _requestId!,
        name: draft.name,
        description: draft.description,
        region: draft.region,
        visibility: draft.visibility,
      );
      if (mounted) Navigator.pop(context, group);
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error =
              error is ApiException ? error.message : 'Không tạo được nhóm';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tạo nhóm cộng đồng'),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              enabled: !_saving,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Tên nhóm',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _region,
              enabled: !_saving,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Khu vực (tùy chọn)',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !_saving,
              maxLength: 300,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Mô tả (tùy chọn)',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<GroupVisibility>(
              value: _visibility,
              decoration: const InputDecoration(labelText: 'Quyền tham gia'),
              items: [
                for (final type in GroupVisibility.values)
                  DropdownMenuItem(value: type, child: Text(type.label)),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _visibility = value!),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: _saving ? null : _create,
        child: const Text('Tạo nhóm'),
      ),
    ],
  );
}
