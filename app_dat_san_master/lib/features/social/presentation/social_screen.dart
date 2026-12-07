import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/errors/api_exception.dart';
import '../../../shared/widgets/app_state_view.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/responsive_layout.dart';
import '../data/social_api.dart';
import 'direct_chat_screen.dart';

class SocialScreen extends StatefulWidget {
  const SocialScreen({super.key, this.api});

  final SocialApi? api;

  @override
  State<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends State<SocialScreen> {
  late final _api = widget.api ?? SocialApi();
  final _search = TextEditingController();
  final _people = <SocialContact>[];
  final _busy = <int>{};
  ContactState _section = ContactState.friend;
  String _query = '';
  bool _loading = false;
  bool _more = false;
  int _page = 0;
  int _revision = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final revision = ++_revision;
    final search = _section == ContactState.none;
    setState(() {
      if (reset) {
        _people.clear();
        _page = 0;
        _more = false;
      }
      _error = null;
      _loading = !search || _query.length >= 2;
    });
    if (!_loading) return;

    try {
      final page = search
          ? await _api.search(_query, _page)
          : await _api.contacts(_section, _page);
      if (!mounted || revision != _revision) return;
      setState(() {
        final shown = _people.map((person) => person.id).toSet();
        _people.addAll(page.where((person) => shown.add(person.id)));
        _page++;
        _more = page.length == SocialApi.contactPageSize;
        _loading = false;
      });
    } on Exception catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _error = _errorMessage(error, 'Không tải được danh sách');
      });
    }
  }

  Future<void> _update(SocialContact contact, {bool dismiss = false}) async {
    if (_busy.contains(contact.id)) return;
    setState(() => _busy.add(contact.id));
    try {
      if (dismiss) {
        await _api.dismiss(contact.id);
      } else if (contact.state == ContactState.incoming) {
        await _api.accept(contact.id);
      } else {
        await _api.request(contact.id);
      }
      if (mounted) await _load(reset: true);
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_errorMessage(error, 'Không cập nhật được lời mời')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(contact.id));
    }
  }

  void _openChat(SocialContact contact) => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => DirectChatScreen(contact: contact, api: _api),
    ),
  );

  void _submitSearch() {
    FocusScope.of(context).unfocus();
    _query = _search.text.trim();
    _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return DefaultTabController(
      length: ContactState.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bạn bè và tin nhắn'),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            isScrollable: !wide,
            tabAlignment: wide ? TabAlignment.fill : TabAlignment.start,
            tabs: const [
              Tab(text: 'Bạn bè'),
              Tab(text: 'Lời mời'),
              Tab(text: 'Đã gửi'),
              Tab(text: 'Tìm bạn'),
            ],
            onTap: (index) {
              final selected = const [
                ContactState.friend,
                ContactState.incoming,
                ContactState.outgoing,
                ContactState.none,
              ][index];
              if (selected == _section) return;
              setState(() => _section = selected);
              _load(reset: true);
            },
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: RefreshIndicator(
              onRefresh: () => _load(reset: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (_section == ContactState.none) ...[
                    TextField(
                      controller: _search,
                      maxLength: 100,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: 'Tên người chơi',
                        hintText: 'Nhập ít nhất 2 ký tự',
                        counterText: '',
                        prefixIcon: const Icon(Icons.person_search_outlined),
                        suffixIcon: IconButton(
                          tooltip: 'Tìm kiếm',
                          onPressed: _submitSearch,
                          icon: const Icon(Icons.search_rounded),
                        ),
                      ),
                      onSubmitted: (_) => _submitSearch(),
                    ),
                    const SizedBox(height: 14),
                  ],
                  for (final person in _people)
                    Padding(
                      key: ValueKey(person.id),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SurfaceCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        onTap: person.state == ContactState.friend
                            ? () => _openChat(person)
                            : null,
                        child: Row(
                          children: [
                            ConversationAvatar(
                              name: person.name,
                              radius: 22,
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
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  switch (person.state) {
                                    ContactState.friend => const Text(
                                        'Nhắn tin riêng',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ContactState.outgoing => const Text(
                                        'Đã gửi lời mời',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ContactState.incoming => const Text(
                                        'Lời mời kết bạn',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.warning,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ContactState.none => const SizedBox.shrink(),
                                  },
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _actions(person),
                          ],
                        ),
                      ),
                    ),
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
                  else if (_people.isEmpty &&
                      (_section != ContactState.none || _query.length >= 2))
                    AppEmptyView(
                      compact: true,
                      icon: Icons.people_outline_rounded,
                      message: switch (_section) {
                        ContactState.friend =>
                          'Chưa có bạn bè. Mở Tìm bạn để gửi lời mời.',
                        ContactState.incoming => 'Chưa có lời mời kết bạn.',
                        ContactState.outgoing => 'Chưa có lời mời đang chờ.',
                        ContactState.none =>
                          'Không tìm thấy người chơi phù hợp.',
                      },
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
        ),
      ),
    );
  }

  Widget _actions(SocialContact person) {
    final busy = _busy.contains(person.id);
    return switch (person.state) {
      ContactState.none => IconButton.filledTonal(
          tooltip: 'Gửi lời mời',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.primarySoft,
            foregroundColor: AppColors.primaryDark,
          ),
          onPressed: busy ? null : () => _update(person),
          icon: const Icon(Icons.person_add_alt_1_outlined),
        ),
      ContactState.friend => IconButton.filledTonal(
          tooltip: 'Nhắn tin',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.primarySoft,
            foregroundColor: AppColors.primaryDark,
          ),
          onPressed: () => _openChat(person),
          icon: const Icon(Icons.chat_bubble_outline_rounded),
        ),
      ContactState.incoming => Wrap(
          spacing: 4,
          children: [
            IconButton.filledTonal(
              tooltip: 'Chấp nhận',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.successSoft,
                foregroundColor: const Color(0xFF065F46),
              ),
              onPressed: busy ? null : () => _update(person),
              icon: const Icon(Icons.check_rounded),
            ),
            IconButton(
              tooltip: 'Từ chối',
              onPressed: busy ? null : () => _update(person, dismiss: true),
              icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
            ),
          ],
        ),
      ContactState.outgoing => IconButton(
          tooltip: 'Hủy lời mời',
          onPressed: busy ? null : () => _update(person, dismiss: true),
          icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary),
        ),
    };
  }

  String _errorMessage(Exception error, String fallback) =>
      error is ApiException ? error.message : fallback;
}
