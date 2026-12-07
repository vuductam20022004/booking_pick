import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/sse_client.dart';
import '../../../shared/widgets/conversation_view.dart';
import '../../../shared/widgets/message_bubble.dart';
import '../data/social_api.dart';

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({super.key, required this.contact, required this.api});

  final SocialContact contact;
  final SocialApi api;

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen>
    with WidgetsBindingObserver {
  final _composer = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <int, DirectMessage>{};
  Timer? _timer;
  SseSubscription? _realtimeSub;
  bool _sseConnected = false;
  int? _latestCursor;
  int? _oldestCursor;
  String? _pendingId;
  String? _pendingText;
  String? _loadError;
  String? _sendError;
  bool _loaded = false;
  bool _refreshing = false;
  bool _loadingOlder = false;
  bool _hasOlder = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
    _startRealtime();
    _startTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _realtimeSub?.cancel();
    _timer?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (ModalRoute.of(context)?.isCurrent ?? false) unawaited(_refresh());
      _startRealtime();
      _startTimer();
    } else {
      _realtimeSub?.cancel();
      _realtimeSub = null;
      _timer?.cancel();
    }
  }

  void _startRealtime() {
    _realtimeSub?.cancel();
    _realtimeSub = SseClient.connect(
      path: ApiEndpoints.realtimeDirectChat,
      requireAuth: true,
      onConnectionChanged: (connected) {
        if (!mounted || _sseConnected == connected) return;
        _sseConnected = connected;
        _startTimer();
      },
      onEvent: (event) {
        if (!mounted || event.event != 'direct_message') return;
        final data = event.jsonData;
        final senderId = (data?['senderId'] as num?)?.toInt();
        final peerId = (data?['peerId'] as num?)?.toInt();
        if (senderId == widget.contact.id || peerId == widget.contact.id) {
          unawaited(_refresh());
        }
      },
    );
  }

  void _startTimer() {
    _timer?.cancel();
    final interval =
        _sseConnected ? const Duration(seconds: 30) : const Duration(seconds: 4);
    _timer = Timer.periodic(interval, (_) {
      if (ModalRoute.of(context)?.isCurrent ?? false) unawaited(_refresh());
    });
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final after = _latestCursor;
    try {
      final batch = await widget.api.messages(widget.contact.id, after: after);
      if (!mounted) return;
      if (_loaded && batch.isEmpty && _loadError == null) return;
      setState(() {
        for (final message in batch) {
          _messages[message.id] = message;
        }
        if (batch.isNotEmpty) {
          _latestCursor = batch.last.id;
          if (after == null) {
            _oldestCursor = batch.first.id;
            _hasOlder = batch.length == SocialApi.messagePageSize;
          }
        }
        _loaded = true;
        _loadError = null;
      });
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () =>
              _loadError =
                  error is ApiException
                      ? error.message
                      : 'Không tải được tin nhắn',
        );
      }
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _older() async {
    final before = _oldestCursor;
    if (_loadingOlder || before == null) return;
    setState(() => _loadingOlder = true);
    try {
      final batch = await widget.api.messages(
        widget.contact.id,
        before: before,
      );
      if (!mounted) return;
      setState(() {
        for (final message in batch) {
          _messages[message.id] = message;
        }
        if (batch.isNotEmpty) _oldestCursor = batch.first.id;
        _hasOlder = batch.length == SocialApi.messagePageSize;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException ? error.message : 'Không tải được tin cũ',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty || !_loaded || _sending) return;
    if (text.length > 1000) {
      setState(() => _sendError = 'Tin nhắn vượt quá 1.000 ký tự');
      return;
    }
    if (_pendingText != text) {
      _pendingText = text;
      _pendingId = const Uuid().v4();
    }
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      final message = await widget.api.send(
        widget.contact.id,
        _pendingId!,
        text,
      );
      if (!mounted) return;
      _composer.clear();
      _pendingId = null;
      _pendingText = null;
      setState(() => _messages[message.id] = message);
      if (_scroll.hasClients) _scroll.jumpTo(0);
      // Advance the poll cursor from the server batch, so a peer message that
      // arrived before this send response is still picked up.
      unawaited(_refresh());
    } on Exception catch (error) {
      if (mounted) {
        setState(
          () =>
              _sendError =
                  error is ApiException
                      ? error.message
                      : 'Chưa gửi được tin nhắn',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages =
        _messages.values.toList()..sort((a, b) => b.id.compareTo(a.id));
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        centerTitle: false,
        titleSpacing: 4,
        title: ConversationTitle(
          name: widget.contact.name,
          subtitle: 'Nhắn tin riêng',
        ),
      ),
      body: SafeArea(
        top: false,
        child: ConversationView(
          messages: [
            for (final message in messages)
              MessageBubble(
                key: ValueKey(message.id),
                body: message.body,
                mine: message.mine,
                sentAt: message.sentAt,
              ),
          ],
          scrollController: _scroll,
          composer: _composer,
          loaded: _loaded,
          sending: _sending,
          loadingOlder: _loadingOlder,
          onSend: _send,
          onReload: _refresh,
          onLoadOlder: _hasOlder ? _older : null,
          loadError: _loadError,
          sendError: _sendError,
          emptyMessage: 'Hãy gửi lời chào đầu tiên.',
          hintText: 'Nhập tin nhắn',
          sendTooltip: 'Gửi tin nhắn',
        ),
      ),
    );
  }
}
