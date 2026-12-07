import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'assistant_panel.dart';

/// Nút nổi mở Trợ lý AI đặt sân, xuất hiện ở góc dưới phải khung chính.
class AssistantFab extends StatelessWidget {
  const AssistantFab({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33065449),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: FloatingActionButton(
        heroTag: 'assistant-fab',
        tooltip: 'Trợ lý đặt sân',
        elevation: 0,
        highlightElevation: 0,
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
        ),
        onPressed: () => AssistantPanel.open(context),
        child: const Icon(Icons.support_agent_rounded, size: 27),
      ),
    );
  }
}
