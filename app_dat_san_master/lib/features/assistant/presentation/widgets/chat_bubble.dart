import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../data/models/assistant_models.dart';

/// Bóng chat trong khung Trợ lý AI.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.turn});

  final ChatTurn turn;

  @override
  Widget build(BuildContext context) {
    final isUser = turn.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(top: 5, right: 8),
              child: Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primaryDeep, AppColors.primary],
                  ),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.sports_tennis_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          Flexible(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              constraints: BoxConstraints(
                maxWidth: math.min(485, MediaQuery.sizeOf(context).width * .79),
              ),
              decoration: BoxDecoration(
                gradient: isUser
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primary, AppColors.primaryDark],
                      )
                    : null,
                color: isUser ? null : AppColors.surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isUser ? 18 : 5),
                  bottomRight: Radius.circular(isUser ? 5 : 18),
                ),
                border: isUser ? null : Border.all(color: AppColors.border),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: turn.isPending
                  ? Semantics(
                      label: 'Trợ lý đang trả lời',
                      child: const _TypingDots(),
                    )
                  : _MarkdownishText(
                      text: turn.communityGames.isEmpty
                          ? turn.content
                          : turn.content.split('\n').first,
                      color: isUser ? Colors.white : AppColors.textPrimary,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkdownishText extends StatelessWidget {
  const _MarkdownishText({required this.text, required this.color});

  final String text;
  final Color color;

  static final RegExp _bold = RegExp(r'\*\*(.+?)\*\*', dotAll: true);

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(color: color, fontSize: 14.5, height: 1.44);

    if (!_bold.hasMatch(text)) {
      return Text(text, style: base);
    }

    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in _bold.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return Text.rich(TextSpan(children: spans), style: base);
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          final t = (_controller.value - index * 0.2) % 1.0;
          final opacity = t < 0.5 ? 0.3 + t : 1.3 - t;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 4),
            child: Opacity(
              opacity: opacity.clamp(0.3, 1.0),
              child: const CircleAvatar(
                radius: 3.5,
                backgroundColor: AppColors.primary,
              ),
            ),
          );
        }),
      ),
    );
  }
}
