import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/sse_client.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/message_bubble.dart';
import '../data/group_api.dart';

class GroupChat extends StatefulWidget {
  const GroupChat({
    super.key,
    required this.group,
    required this.api,
    required this.onAccessLost,
  });

  final CommunityGroup group;
  final GroupApi api;
  final VoidCallback onAccessLost;

  @override
  State<GroupChat> createState() => _GroupChatState();
}

class _GroupChatState extends State<GroupChat> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <int, GroupMessage>{};
  Timer? _timer;
  SseSubscription? _realtimeSub;
  bool _sseConnected = false;
  int? _cursor, _oldest;
  ({String id, String text})? _pending;
  bool _polling = false,
      _loadingOlder = false,
      _sending = false,
      _hasOlder = false;
  bool _accessLost = false;
  String? _loadError, _sendError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll();
    _startRealtime();
    _startTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_accessLost) {
      if (ModalRoute.of(context)?.isCurrent ?? false) _poll();
      _startRealtime();
      _startTimer();
    } else {
      _realtimeSub?.cancel();
      _realtimeSub = null;
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _realtimeSub?.cancel();
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _startRealtime() {
    _realtimeSub?.cancel();
    _realtimeSub = SseClient.connect(
      path: ApiEndpoints.realtimeGroupChat(widget.group.id),
      requireAuth: true,
      onConnectionChanged: (connected) {
        if (!mounted || _sseConnected == connected) return;
        _sseConnected = connected;
        _startTimer();
      },
      onEvent: (event) {
        if (!mounted || _accessLost || event.event != 'group_message') return;
        unawaited(_poll());
      },
    );
  }

  void _startTimer() {
    _timer?.cancel();
    final interval =
        _sseConnected ? const Duration(seconds: 30) : const Duration(seconds: 4);
    _timer = Timer.periodic(interval, (_) {
      if (ModalRoute.of(context)?.isCurrent ?? false) _poll();
    });
  }

  void _merge(GroupMessage message) {
    final existing = _messages[message.id];
    if (existing == null || existing.revision <= message.revision) {
      _messages[message.id] = message;
    }
  }

  Future<void> _poll() async {
    if (_polling || _accessLost) return;
    _polling = true;
    try {
      for (var batch = 0; batch < 3; batch++) {
        final after = _cursor;
        final page = await widget.api.messages(widget.group.id, after: after);
        if (!mounted || _accessLost) return;
        if (after != null && page.messages.isEmpty && _loadError == null) break;
        setState(() {
          for (final message in page.messages) {
            // Keep revisions for unloaded messages so an older in-flight page
            // cannot restore a message that was just hidden.
            _merge(message);
          }
          if (after == null) {
            _oldest = page.messages.firstOrNull?.id;
            _hasOlder = page.hasMore;
          }
          _cursor = page.cursor;
          _loadError = null;
        });
        if (after == null || !page.hasMore) break;
      }
    } on Exception catch (error) {
      if (mounted && !_handleAccessError(error)) {
        setState(() => _loadError = _label(error, 'Không tải được tin nhắn'));
      }
    } finally {
      _polling = false;
    }
  }

  Future<void> _loadOlder() async {
    final oldest = _oldest;
    if (oldest == null || _loadingOlder || _accessLost) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await widget.api.messages(widget.group.id, before: oldest);
      if (!mounted || _accessLost) return;
      setState(() {
        for (final message in page.messages) {
          _merge(message);
        }
        _oldest = page.messages.firstOrNull?.id ?? oldest;
        _hasOlder = page.hasMore;
      });
    } on Exception catch (error) {
      if (mounted && !_handleAccessError(error)) {
        _snack(_label(error, 'Không tải được tin cũ'));
      }
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending || _cursor == null || _accessLost) return;
    if (text.length > 1000) {
      setState(() => _sendError = 'Tin nhắn tối đa 1.000 ký tự.');
      return;
    }
    if (_pending?.text != text) _pending = (id: const Uuid().v4(), text: text);
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final message = await widget.api.send(
        widget.group.id,
        _pending!.id,
        text,
      );
      if (!mounted || _accessLost) return;
      _input.clear();
      _pending = null;
      setState(() => _merge(message));
      if (_scroll.hasClients) _scroll.jumpTo(0);
      // The last server cursor is kept until polling delivers all intervening messages.
      unawaited(_poll());
    } on Exception catch (error) {
      if (mounted && !_handleAccessError(error)) {
        setState(() => _sendError = _label(error, 'Chưa gửi được tin nhắn'));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _hide(GroupMessage message) async {
    try {
      await widget.api.hide(widget.group.id, message.id);
      if (mounted) await _poll();
    } on Exception catch (error) {
      if (mounted) _snack(_label(error, 'Không ẩn được tin nhắn'));
    }
  }

  bool _handleAccessError(Exception error) {
    if (_accessLost) return true;
    if (error is! ApiException || !{401, 403, 404}.contains(error.statusCode)) {
      return false;
    }
    _accessLost = true;
    _timer?.cancel();
    _messages.clear();
    _pending = null;
    _input.clear();
    widget.onAccessLost();
    return true;
  }

  String _label(Exception error, String fallback) =>
      error is ApiException ? error.message : fallback;

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final oldest = _oldest;
    final items =
        _messages.values
            .where((message) => oldest == null || message.id >= oldest)
            .toList()
          ..sort((a, b) => b.id.compareTo(a.id));
    return ConversationView(
      messages: [
        for (final message in items)
          MessageBubble(
            key: ValueKey(message.id),
            sender: message.mine ? 'Bạn' : message.senderName,
            body: message.hidden ? 'Tin nhắn đã được ẩn' : message.body!,
            mine: message.mine,
            sentAt: message.sentAt,
            hidden: message.hidden,
            onHide:
                widget.group.owner && !message.hidden
                    ? () => _hide(message)
                    : null,
          ),
      ],
      scrollController: _scroll,
      composer: _input,
      loaded: _cursor != null,
      sending: _sending,
      loadingOlder: _loadingOlder,
      onSend: _send,
      onReload: _poll,
      onLoadOlder: _hasOlder ? _loadOlder : null,
      loadError: _loadError,
      sendError: _sendError,
      emptyMessage: 'Gửi lời chào đầu tiên cho nhóm.',
      hintText: 'Nhập tin nhắn nhóm',
      sendTooltip: 'Gửi tin nhắn nhóm',
    );
  }
}
