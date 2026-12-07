import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/core/constants/app_assets.dart';
import 'package:app_dat_san_master/features/review/data/models/review_vote.dart';
import 'package:app_dat_san_master/features/review/presentation/providers/review_provider.dart';

void showRatingDialog(
  BuildContext context, {
  required int sanId,
  required int userId,
}) {
  showDialog<void>(
    context: context,
    builder: (_) => _RatingDialogContent(sanId: sanId, userId: userId),
  );
}

class _RatingDialogContent extends StatefulWidget {
  const _RatingDialogContent({required this.sanId, required this.userId});

  final int sanId;
  final int userId;

  @override
  State<_RatingDialogContent> createState() => _RatingDialogContentState();
}

class _RatingDialogContentState extends State<_RatingDialogContent> {
  final _commentController = TextEditingController();
  double _ratingValue = 5.0;
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final review = ReviewVote(
      sanId: widget.sanId,
      userId: widget.userId,
      binhLuan: _commentController.text.trim(),
      soSao: _ratingValue.roundToDouble(),
    );

    final reviewProvider = context.read<ReviewProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final success = await reviewProvider.submitReview(review, widget.sanId);
      if (success) {
        navigator.pop();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Đánh giá thành công!'),
            backgroundColor: AppColors.primary,
          ),
        );
      } else {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Chưa thể gửi đánh giá (chỉ áp dụng cho đơn đã thanh toán).'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 20,
                    backgroundImage: AssetImage(AppAssets.avatarPlaceholder),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Đánh giá trải nghiệm sân',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        Text(
                          'Chia sẻ nhận xét giúp cộng đồng chọn sân tốt hơn',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: RatingBar.builder(
                  initialRating: _ratingValue,
                  minRating: 1,
                  allowHalfRating: false,
                  itemCount: 5,
                  itemSize: 34,
                  itemPadding: const EdgeInsets.symmetric(horizontal: 4),
                  unratedColor: AppColors.border,
                  itemBuilder: (_, __) => const Icon(
                    Icons.star_rounded,
                    color: AppColors.accent,
                  ),
                  onRatingUpdate: (value) => _ratingValue = value,
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Mặt sân, ánh sáng, dịch vụ tại sân thế nào?...',
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'Đang gửi…' : 'Gửi Đánh Giá'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
