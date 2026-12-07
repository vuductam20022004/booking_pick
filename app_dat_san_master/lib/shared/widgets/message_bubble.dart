import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.body,
    required this.mine,
    required this.sentAt,
    this.sender,
    this.onHide,
    this.hidden = false,
  });

  final String body;
  final bool mine;
  final DateTime sentAt;
  final String? sender;
  final VoidCallback? onHide;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final outgoing = mine && !hidden;
    final foreground = outgoing ? Colors.white : AppColors.textPrimary;
    final metadata =
        outgoing
            ? Colors.white.withValues(alpha: .84)
            : AppColors.textSecondary;
    const corner = Radius.circular(18);

    return LayoutBuilder(
      builder:
          (context, constraints) => Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                maxWidth: math.min(540, constraints.maxWidth * .80),
              ),
              decoration: BoxDecoration(
                gradient:
                    outgoing
                        ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppColors.primary, AppColors.primaryDark],
                        )
                        : null,
                color:
                    outgoing
                        ? null
                        : (hidden ? AppColors.surfaceMuted : colors.surface),
                border:
                    outgoing
                        ? null
                        : Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
                borderRadius: BorderRadius.only(
                  topLeft: corner,
                  topRight: corner,
                  bottomLeft: mine ? corner : const Radius.circular(5),
                  bottomRight: mine ? const Radius.circular(5) : corner,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (sender != null || onHide != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (sender != null)
                            Flexible(
                              child: Text(
                                sender!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: outgoing ? Colors.white : AppColors.primaryDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          if (sender != null && onHide != null)
                            const SizedBox(width: 6),
                          if (onHide != null)
                            SizedBox(
                              width: 26,
                              height: 24,
                              child: PopupMenuButton<int>(
                                tooltip: 'Thao tác tin nhắn',
                                icon: Icon(
                                  Icons.more_horiz,
                                  size: 17,
                                  color: metadata,
                                ),
                                padding: EdgeInsets.zero,
                                onSelected: (_) => onHide!(),
                                itemBuilder:
                                    (_) => const [
                                      PopupMenuItem(
                                        value: 0,
                                        child: Text('Ẩn tin nhắn'),
                                      ),
                                    ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  SelectableText(
                    body,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: hidden ? metadata : foreground,
                      height: 1.42,
                      fontStyle: hidden ? FontStyle.italic : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.bottomRight,
                    widthFactor: 1,
                    child: Text(
                      DateFormat('HH:mm').format(sentAt.toLocal()),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: metadata,
                        fontSize: 11,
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
