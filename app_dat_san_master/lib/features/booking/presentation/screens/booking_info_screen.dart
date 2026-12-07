import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/payment_screen.dart';
import 'package:app_dat_san_master/features/profile/data/models/user.dart';
import 'package:app_dat_san_master/features/profile/presentation/providers/user_provider.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class BookingInfoScreen extends StatefulWidget {
  final DateTime selectedDate;
  final Set<Offset> selectedSlots;
  final List<String> courts;
  final List<String> timeSlots;
  final double totalCost;
  final String nameSan;
  final String diaChi;
  final int idSan;
  final DateTime? lockExpiresAt;

  const BookingInfoScreen({
    super.key,
    required this.selectedDate,
    required this.selectedSlots,
    required this.courts,
    required this.timeSlots,
    required this.totalCost,
    required this.nameSan,
    required this.diaChi,
    required this.idSan,
    this.lockExpiresAt,
  });

  @override
  State<BookingInfoScreen> createState() => _BookingInfoScreenState();
}

class _BookingInfoScreenState extends State<BookingInfoScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _money = NumberFormat.decimalPattern('vi_VN');

  User? currentUser;
  bool _isLoading = true;
  Timer? _lockCountdownTimer;
  Duration? _remainingLock;

  @override
  void initState() {
    super.initState();
    _initLockCountdown();
    final userProvider = context.read<UserProvider>();
    Future.microtask(() async {
      await userProvider.fetchProfileUsers();
      if (!mounted) return;
      final user = userProvider.profileUser;
      if (user != null) {
        _nameController.text = user.fullName;
        _phoneController.text = user.phone;
      }
      setState(() {
        currentUser = user;
        _isLoading = false;
      });
    });
  }

  @override
  void dispose() {
    _lockCountdownTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _initLockCountdown() {
    final expiresAt = widget.lockExpiresAt;
    if (expiresAt == null) return;
    _updateRemainingLock(expiresAt);
    _lockCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _updateRemainingLock(expiresAt);
    });
  }

  void _updateRemainingLock(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now().toUtc());
    setState(() {
      _remainingLock = diff.isNegative ? Duration.zero : diff;
    });
  }

  String _formatCountdown(Duration d) {
    final totalSecs = d.inSeconds.clamp(0, 3600);
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String _formatDuration(int minutes) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (hours == 0) return '$mins phút';
    if (mins == 0) return '$hours giờ';
    return '${hours}h${mins.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thông tin đặt sân')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (currentUser == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thông tin đặt sân')),
        body: const AppErrorView(
          message: 'Không tải được hồ sơ người đặt. Vui lòng đăng nhập lại.',
        ),
      );
    }

    final sortedSlots = widget.selectedSlots.toList()
      ..sort((a, b) {
        final byRow = a.dx.compareTo(b.dx);
        return byRow != 0 ? byRow : a.dy.compareTo(b.dy);
      });
    final totalMinutes = sortedSlots.length * 30;
    final dateStr = DateFormat('dd/MM/yyyy').format(widget.selectedDate);

    return Scaffold(
      appBar: AppBar(title: const Text('Thông tin đặt sân')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          child: ResponsiveCenter(
            maxWidth: 680,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_remainingLock != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _remainingLock! > Duration.zero
                          ? const Color(0xFFEDE7F6)
                          : const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _remainingLock! > Duration.zero
                            ? const Color(0xFF5E35B1)
                            : const Color(0xFFFB8C00),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_clock,
                          size: 18,
                          color: _remainingLock! > Duration.zero
                              ? const Color(0xFF5E35B1)
                              : const Color(0xFFE65100),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _remainingLock! > Duration.zero
                                ? 'Đang tạm khóa khung giờ cho bạn · còn ${_formatCountdown(_remainingLock!)}'
                                : 'Đã hết thời gian tạm khóa 10 phút, vui lòng kiểm tra lại khung giờ.',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _remainingLock! > Duration.zero
                                  ? const Color(0xFF4527A0)
                                  : const Color(0xFFE65100),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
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
                              Icons.sports_tennis_rounded,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.nameSan,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.diaChi,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          StatusPill(
                            icon: Icons.calendar_today_outlined,
                            label: 'Ngày $dateStr',
                            tone: StatusTone.brand,
                          ),
                          StatusPill(
                            icon: Icons.schedule_rounded,
                            label: 'Tổng giờ: ${_formatDuration(totalMinutes)}',
                            tone: StatusTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final slot in sortedSlots)
                            Builder(
                              builder: (_) {
                                final courtName = widget.courts[slot.dx.toInt()];
                                final time = widget.timeSlots[slot.dy.toInt()];
                                final startTime = DateTime.parse(
                                  '2000-01-01 $time:00',
                                );
                                final endTime = startTime.add(
                                  const Duration(minutes: 30),
                                );
                                final endStr = DateFormat('HH:mm').format(
                                  endTime,
                                );
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Text(
                                    'Sân $courtName · $time – $endStr',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Tạm tính tiền sân',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Text(
                            '${_money.format(widget.totalCost.round())} đ',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SurfaceCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Thông tin người đặt',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Họ và tên',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          hintText: 'Nhập tên người đặt',
                          prefixIcon: Icon(
                            Icons.person_outline_rounded,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Số điện thoại liên hệ',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          hintText: 'Nhập số điện thoại',
                          prefixIcon: Icon(Icons.phone_outlined, size: 20),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Ghi chú cho sân (tuỳ chọn)',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _noteController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'Ví dụ: thuê thêm 2 vợt, chuẩn bị bóng...',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final phone = _phoneController.text.trim();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaymentScreen(
                            idSan: widget.idSan,
                            selectedDate: widget.selectedDate,
                            selectedSlots: widget.selectedSlots,
                            courts: widget.courts,
                            timeSlots: widget.timeSlots,
                            nameSan: widget.nameSan,
                            diaChi: widget.diaChi,
                            phone: phone.isEmpty ? currentUser!.phone : phone,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 19),
                    label: const Text('Xác nhận và thanh toán'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
