import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import 'app_state_view.dart';
import 'message_bubble.dart';

class ConversationAvatar extends StatelessWidget {
  const ConversationAvatar({
    super.key,
    required this.name,
    required this.foreground,
    required this.background,
    this.icon,
    this.radius = 18,
  });

  final String name;
  final Color foreground;
  final Color background;
  final IconData? icon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final initials =
        name.trim().isEmpty
            ? ''
            : (parts.first.characters.first +
                    (parts.length > 1 ? parts.last.characters.first : ''))
                .toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      foregroundColor: foreground,
      child:
          icon != null || initials.isEmpty
              ? Icon(icon ?? Icons.person_outline, size: 20)
              : Text(
                initials,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
    );
  }
}

class ConversationTitle extends StatelessWidget {
  const ConversationTitle({
    super.key,
    required this.name,
    required this.subtitle,
    this.icon,
  });

  final String name;
  final String subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground =
        DefaultTextStyle.of(context).style.color ?? theme.colorScheme.onSurface;
    return Row(
      children: [
        ConversationAvatar(
          name: name,
          icon: icon,
          foreground: foreground,
          background: foreground.withValues(alpha: .16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: foreground.withValues(alpha: .86),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ConversationView extends StatelessWidget {
  const ConversationView({
    super.key,
    required this.messages,
    required this.scrollController,
    required this.composer,
    required this.loaded,
    required this.sending,
    required this.loadingOlder,
    required this.onSend,
    required this.onReload,
    required this.emptyMessage,
    required this.hintText,
    required this.sendTooltip,
    this.onLoadOlder,
    this.loadError,
    this.sendError,
  });

  /// Newest messages come first, matching the reverse scroll order.
  final List<MessageBubble> messages;
  final ScrollController scrollController;
  final TextEditingController composer;
  final bool loaded;
  final bool sending;
  final bool loadingOlder;
  final VoidCallback onSend;
  final VoidCallback onReload;
  final VoidCallback? onLoadOlder;
  final String emptyMessage;
  final String hintText;
  final String sendTooltip;
  final String? loadError;
  final String? sendError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width > 820;
    return ColoredBox(
      color: AppColors.background,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 820),
          decoration:
              wide
                  ? const BoxDecoration(
                    color: Color(0xFFF7FAFC),
                    border: Border.symmetric(
                      vertical: BorderSide(color: AppColors.border),
                    ),
                  )
                  : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (loadError case final message?)
                _ConversationError(message: message, onReload: onReload),
              Expanded(child: _history()),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      blurRadius: 12,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (sendError case final message?) ...[
                          _ConversationError(message: message),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: composer,
                                enabled: loaded,
                                readOnly: sending,
                                minLines: 1,
                                maxLines: 4,
                                maxLength: 1000,
                                keyboardType: TextInputType.multiline,
                                decoration: InputDecoration(
                                  hintText: hintText,
                                  counterText: '',
                                  filled: true,
                                  fillColor: colors.surfaceContainerHighest,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: BorderSide.none,
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: BorderSide.none,
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                    borderSide: const BorderSide(
                                      color: AppColors.primary,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: composer,
                              builder:
                                  (context, draft, _) => IconButton.filled(
                                    tooltip: sendTooltip,
                                    style: IconButton.styleFrom(
                                      minimumSize: const Size(46, 46),
                                      backgroundColor: AppColors.primary,
                                    ),
                                    onPressed:
                                        loaded &&
                                                !sending &&
                                                draft.text.trim().isNotEmpty
                                            ? onSend
                                            : null,
                                    icon:
                                        sending
                                            ? const SizedBox.square(
                                              dimension: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: Colors.white,
                                                semanticsLabel: 'Đang gửi',
                                              ),
                                            )
                                            : const Icon(Icons.send_rounded),
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _history() {
    if (!loaded) {
      return loadError == null
          ? const Center(child: CircularProgressIndicator())
          : const SizedBox.shrink();
    }
    if (messages.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: AppEmptyView(
            compact: true,
            icon: Icons.forum_outlined,
            message: emptyMessage,
          ),
        ),
      );
    }
    return ListView.builder(
      controller: scrollController,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: messages.length + (onLoadOlder == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index == messages.length) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: OutlinedButton.icon(
                onPressed: loadingOlder ? null : onLoadOlder,
                icon: const Icon(Icons.history_rounded, size: 16),
                label: Text(loadingOlder ? 'Đang tải…' : 'Xem tin cũ'),
              ),
            ),
          );
        }
        final message = messages[index];
        final day = message.sentAt.toLocal();
        final showDay =
            index + 1 == messages.length ||
            !DateUtils.isSameDay(day, messages[index + 1].sentAt.toLocal());
        return Column(
          key: message.key,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [if (showDay) _ConversationDay(day), message],
        );
      },
    );
  }
}

class _ConversationDay extends StatelessWidget {
  const _ConversationDay(this.day);

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final label =
        DateUtils.isSameDay(day, today)
            ? 'Hôm nay'
            : DateUtils.isSameDay(day, yesterday)
            ? 'Hôm qua'
            : DateFormat('dd/MM/yyyy').format(day);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConversationError extends StatelessWidget {
  const _ConversationError({required this.message, this.onReload});

  final String message;
  final VoidCallback? onReload;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.errorSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, size: 18, color: AppColors.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
            if (onReload != null)
              TextButton(onPressed: onReload, child: const Text('Tải lại')),
          ],
        ),
      ),
    );
  }
}
