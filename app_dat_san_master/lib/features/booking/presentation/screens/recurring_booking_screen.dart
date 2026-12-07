import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/booking_repository.dart';
import '../../data/models/recurring_booking.dart';
import '../widgets/recurring_booking_details.dart';

class RecurringBookingScreen extends StatefulWidget {
  const RecurringBookingScreen({
    super.key,
    required this.clubName,
    required this.request,
    this.repository,
  });

  final String clubName;
  final WeeklyBookingRequest request;
  final BookingRepository? repository;

  @override
  State<RecurringBookingScreen> createState() => _RecurringBookingScreenState();
}

class _RecurringBookingScreenState extends State<RecurringBookingScreen> {
  late final _repository = widget.repository ?? BookingRepository();
  late final _first = DateTime.parse(widget.request.firstDate);
  late DateTime _end = DateTime.parse(widget.request.untilDate);
  RecurringBookingPreview? _preview;
  RecurringBookingReceipt? _receipt;
  String? _error, _quoteCode, _idempotencyKey;
  bool _busy = false;

  static const _weekdays = [
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
    'Chủ nhật',
  ];

  Future<void> _pickEnd() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: _first.add(const Duration(days: 7)),
      lastDate: _first.add(const Duration(days: 181)),
      helpText: 'Chọn ngày kết thúc',
    );
    if (!mounted || date == null) return;
    _setEnd(date);
  }

  void _setEnd(DateTime date) {
    if (date == _end) return;
    setState(() {
      _end = date;
      _preview = null;
      _error = null;
    });
  }

  Future<void> _quote() async {
    setState(() {
      _busy = true;
      _error = null;
      _preview = null;
    });
    try {
      final date = DateFormat('yyyy-MM-dd').format(_end);
      final result = await _repository.quoteRecurring(
        widget.request.withEndDate(date),
      );
      if (!mounted) return;
      setState(() {
        if (_quoteCode != result.quoteCode) {
          _quoteCode = result.quoteCode;
          _idempotencyKey = const Uuid().v4();
        }
        _preview = result;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Chưa lấy được lịch định kỳ. Bạn thử lại nhé.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final preview = _preview;
    final key = _idempotencyKey;
    if (preview == null || !preview.canBook || key == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _repository.submitRecurring(
        preview,
        idempotencyKey: key,
      );
      if (mounted) setState(() => _receipt = result);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          if (error.statusCode == 409) _preview = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Chưa nhận được xác nhận. Bạn có thể gửi lại yêu cầu này.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = _preview;
    final receipt = _receipt;
    final request = widget.request;
    final format = DateFormat('dd/MM/yyyy');

    return Scaffold(
      appBar: AppBar(title: const Text('Đặt sân định kỳ')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                SurfaceCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.event_repeat_rounded,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.clubName,
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Sân ${request.fieldName} · ${_weekdays[_first.weekday - 1]} hằng tuần',
                                  style: const TextStyle(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          StatusPill(
                            icon: Icons.schedule_rounded,
                            label:
                                '${request.timeStart} · ${request.durationMinutes} phút mỗi buổi',
                            tone: StatusTone.neutral,
                          ),
                          StatusPill(
                            icon: Icons.flag_outlined,
                            label: 'Bắt đầu ${format.format(_first)}',
                            tone: StatusTone.brand,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed:
                                _busy || receipt != null ? null : _pickEnd,
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 17,
                            ),
                            label: Text('Đến ${format.format(_end)}'),
                          ),
                          if (receipt == null)
                            ActionChip(
                              avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                              label: const Text('2 tháng'),
                              onPressed: _busy
                                  ? null
                                  : () {
                                      final lastDay = DateTime(
                                        _first.year,
                                        _first.month + 3,
                                        0,
                                      ).day;
                                      final day = _first.day < lastDay
                                          ? _first.day
                                          : lastDay;
                                      _setEnd(
                                        DateTime(
                                          _first.year,
                                          _first.month + 2,
                                          day - 1,
                                        ),
                                      );
                                    },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (receipt != null)
                  SurfaceCard(
                    color: AppColors.successSoft.withValues(alpha: 0.55),
                    borderColor: const Color(0xFFA7F3D0),
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Đã đặt ${receipt.bookingIds.length} buổi',
                          style: theme.textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Các đơn đã có trong Lịch sử đặt sân.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Hoàn tất'),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  if (preview != null) ...[
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RecurringBookingDetails(
                            preview: preview,
                            expanded: true,
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Trả sau tại sân theo từng buổi',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              Text(
                                'Tổng ${NumberFormat.decimalPattern('vi').format(preview.totalPrice)} đ',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (!preview.canBook) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.warningSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFFDE68A),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 18,
                                    color: Color(0xFF92400E),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Có buổi đã bận. Chọn lại khoảng ngày hoặc đổi sân con, giờ chơi để đặt cả chuỗi.',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF78350F),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.errorSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (preview?.canBook == true)
                    FilledButton.icon(
                      onPressed: _confirm,
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('Xác nhận cả chuỗi'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _quote,
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Xem lịch và báo giá'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
