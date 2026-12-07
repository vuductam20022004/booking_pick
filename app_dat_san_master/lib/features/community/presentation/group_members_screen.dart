import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../../social/data/social_api.dart';
import '../data/group_api.dart';

enum _MemberAction { remove, transfer, revoke }

class GroupMembersScreen extends StatefulWidget {
  const GroupMembersScreen({
    super.key,
    required this.group,
    required this.api,
    this.social,
  });
  final CommunityGroup group;
  final GroupApi api;
  final SocialApi? social;

  @override
  State<GroupMembersScreen> createState() => _GroupMembersScreenState();
}

class _GroupMembersScreenState extends State<GroupMembersScreen> {
  late bool _owner;
  final _people = <GroupMember>[];
  int _page = 0;
  bool _loading = false, _more = false, _changing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _owner = widget.group.owner;
    _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _page = 0;
        _people.clear();
      }
    });
    try {
      final list = await widget.api.members(widget.group.id, page: _page);
      if (!mounted) return;
      setState(() {
        final shown = _people.map((person) => person.id).toSet();
        _people.addAll(list.where((person) => shown.add(person.id)));
        _page++;
        _more = list.length == GroupApi.pageSize;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          if (error is ApiException &&
              {401, 403, 404}.contains(error.statusCode)) {
            _people.clear();
            _owner = false;
          }
          _error = _message(error);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _invite() async {
    final contact = await showDialog<SocialContact>(
      context: context,
      builder: (_) => _InvitePicker(api: widget.social ?? SocialApi()),
    );
    if (!mounted || contact == null) return;
    await _change(() => widget.api.invite(widget.group.id, contact.id));
  }

  String _actionTitle(_MemberAction action) => switch (action) {
        _MemberAction.remove => 'Mời ra khỏi nhóm',
        _MemberAction.transfer => 'Chuyển quyền chủ nhóm',
        _MemberAction.revoke => 'Thu hồi lời mời',
      };

  Future<void> _act(GroupMember person, _MemberAction action) async {
    final label = _actionTitle(action);
    final agreed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(label),
        content: Text(person.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (!mounted || agreed != true) return;
    await _change(() async {
      switch (action) {
        case _MemberAction.remove:
          await widget.api.remove(widget.group.id, person.id);
        case _MemberAction.revoke:
          await widget.api.revoke(widget.group.id, person.id);
        case _MemberAction.transfer:
          final updated = await widget.api.transfer(widget.group.id, person.id);
          if (mounted) setState(() => _owner = updated.owner);
      }
    });
  }

  Future<void> _change(Future<void> Function() action) async {
    if (_changing || _loading) return;
    setState(() => _changing = true);
    try {
      await action();
      if (mounted) await _load(reset: true);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  String _message(Exception error) =>
      error is ApiException ? error.message : 'Không tải được thành viên';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Thành viên'),
      actions: [
        if (_owner)
          IconButton(
            tooltip: 'Mời bạn bè',
            onPressed: _changing || _loading ? null : _invite,
            icon: const Icon(Icons.person_add_alt_outlined),
          ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ResponsiveCenter(
        maxWidth: 740,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.group.description.isNotEmpty) ...[
              SurfaceCard(
                color: AppColors.primarySoft.withValues(alpha: 0.5),
                borderColor: AppColors.primaryLight,
                padding: const EdgeInsets.all(14),
                child: Text(
                  widget.group.description,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.primaryDeep,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            for (final person in _people)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      ConversationAvatar(
                        name: person.name,
                        foreground: AppColors.primaryDark,
                        background: AppColors.primarySoft,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              person.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            if (person.owner || person.invited) ...[
                              const SizedBox(height: 4),
                              StatusPill(
                                label: person.owner
                                    ? 'Chủ nhóm'
                                    : 'Đang chờ nhận lời',
                                tone: person.owner
                                    ? StatusTone.brand
                                    : StatusTone.warning,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_owner && !person.owner)
                        PopupMenuButton<_MemberAction>(
                          enabled: !_changing && !_loading,
                          tooltip: 'Quản lý thành viên',
                          onSelected: (action) => _act(person, action),
                          itemBuilder: (_) => [
                            for (final action in person.invited
                                ? [_MemberAction.revoke]
                                : [
                                    _MemberAction.remove,
                                    _MemberAction.transfer,
                                  ])
                              PopupMenuItem(
                                value: action,
                                child: Text(_actionTitle(action)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              SurfaceCard(
                child: Row(
                  children: [
                    Expanded(child: Text(_error!)),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
              )
            else if (_more)
              Center(
                child: TextButton(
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

class _InvitePicker extends StatefulWidget {
  const _InvitePicker({required this.api});
  final SocialApi api;

  @override
  State<_InvitePicker> createState() => _InvitePickerState();
}

class _InvitePickerState extends State<_InvitePicker> {
  final _friends = <SocialContact>[];
  int _page = 0;
  bool _loading = false, _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final friends = await widget.api.contacts(ContactState.friend, _page);
      if (!mounted) return;
      setState(() {
        _friends.addAll(friends);
        _page++;
        _more = friends.length == SocialApi.contactPageSize;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error is ApiException ? error.message : 'Không tải được bạn bè',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Mời bạn bè vào nhóm'),
    content: SizedBox(
      width: 340,
      height: 300,
      child: ListView(
        children: [
          for (final friend in _friends)
            ListTile(
              leading: ConversationAvatar(
                name: friend.name,
                foreground: AppColors.primaryDark,
                background: AppColors.primarySoft,
              ),
              title: Text(
                friend.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: const Icon(Icons.add_circle_outline_rounded, size: 19),
              onTap: () => Navigator.pop(context, friend),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            ListTile(title: Text(_error!), onTap: _next)
          else if (_friends.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Thêm bạn bè để gửi lời mời vào nhóm.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else if (_more)
            TextButton(onPressed: _next, child: const Text('Xem thêm')),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  );
}
