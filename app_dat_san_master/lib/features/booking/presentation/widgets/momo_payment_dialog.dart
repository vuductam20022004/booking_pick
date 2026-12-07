import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/payment_repository.dart';

class MomoPaymentDialog extends StatefulWidget {
  const MomoPaymentDialog({
    super.key,
    required this.bookingId,
    this.repository,
  });

  final int bookingId;
  final PaymentRepository? repository;

  @override
  State<MomoPaymentDialog> createState() => _MomoPaymentDialogState();
}

class _MomoPaymentDialogState extends State<MomoPaymentDialog> {
  static const _momo = AppColors.momo;
  late final PaymentRepository _repository =
      widget.repository ?? PaymentRepository();
  Timer? _timer;
  bool _loading = true;
  bool _checking = false;
  String? _error;
  String? _notice;
  String? _qrData;
  Uri? _appUrl;
  Uri? _webUrl;
  int? _amount;

  @override
  void initState() {
    super.initState();
    unawaited(_create());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _create() async {
    try {
      final data = await _repository.createMomoPayment(
        bookingId: widget.bookingId,
      );
      if (!mounted) return;
      if (data['status'] == 'PAID') {
        _closePaid();
        return;
      }
      if (data['resultCode'] != 0) {
        _showError(
          data['message']?.toString() ?? 'MoMo chưa tạo được giao dịch.',
        );
        return;
      }
      final orderId = data['orderId'];
      final amount = data['amount'];
      final qrData = _value(data['qrCodeUrl']);
      final appUrl = Uri.tryParse(_value(data['deeplink']) ?? '');
      final webUrl = Uri.tryParse(_value(data['payUrl']) ?? '');
      if (orderId is! String ||
          orderId.isEmpty ||
          amount is! int ||
          amount <= 0) {
        _showError('Không đọc được giao dịch từ máy chủ.');
        return;
      }
      setState(() {
        _amount = amount;
        _appUrl = appUrl?.scheme == 'momo' ? appUrl : null;
        _webUrl =
            webUrl?.scheme == 'https' && webUrl!.hasAuthority ? webUrl : null;
        _qrData = qrData ?? _appUrl?.toString() ?? _webUrl?.toString();
        _loading = false;
      });
      _timer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(_checkStatus(orderId)),
      );
      unawaited(_checkStatus(orderId));
    } on ApiException catch (error) {
      _showError(error.message);
    } on TypeError {
      _showError('Không đọc được giao dịch từ máy chủ.');
    }
  }

  Future<void> _checkStatus(String orderId) async {
    if (_checking) return;
    _checking = true;
    try {
      final data = await _repository.checkPaymentStatus(orderId);
      if (!mounted) return;
      if (data['isPaid'] == true && data['status'] == 'PAID') {
        _closePaid();
      } else if (data['status'] == 'FAILED') {
        _timer?.cancel();
        _showError(
          'Giao dịch đã hết hạn hoặc chưa thành công. Bạn có thể tạo mã mới.',
        );
      }
    } on ApiException {
      // Lần kiểm tra tiếp theo tiếp tục dùng cùng mã giao dịch.
    } finally {
      _checking = false;
    }
  }

  void _closePaid() {
    _timer?.cancel();
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop(true);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = message;
    });
  }

  void _retry() {
    setState(() {
      _error = null;
      _notice = null;
      _loading = true;
    });
    unawaited(_create());
  }

  String? _value(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  Future<void> _openMomo() async {
    try {
      if (!kIsWeb &&
          _appUrl != null &&
          await launchUrl(_appUrl!, mode: LaunchMode.externalApplication)) {
        return;
      }
      if (_webUrl != null &&
          await launchUrl(_webUrl!, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      if (!kIsWeb && _webUrl != null) {
        try {
          if (await launchUrl(_webUrl!, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {
          // Hiện hướng dẫn quét mã nếu thiết bị không mở được trang MoMo.
        }
      }
    }
    if (mounted) {
      setState(() {
        _notice = _qrData == null
            ? 'Chưa mở được MoMo. Bạn có thể đóng và thử lại.'
            : 'Bạn hãy quét mã bằng ứng dụng MoMo trên điện thoại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.momoSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.account_balance_wallet_outlined,
              color: _momo,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Text('Thanh toán MoMo')),
        ],
      ),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                'Đơn #${widget.bookingId}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading) ...[
              const CircularProgressIndicator(color: _momo),
              const SizedBox(height: 12),
              const Text('Đang mở giao dịch…'),
            ] else if (_error != null) ...[
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: color.error),
              ),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _momo),
                onPressed: _retry,
                child: const Text('Thử lại'),
              ),
            ] else ...[
              Text(
                NumberFormat.currency(
                  locale: 'vi_VN',
                  symbol: '₫',
                  decimalDigits: 0,
                ).format(_amount),
                style: const TextStyle(
                  color: _momo,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_qrData != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFFBCFE8),
                      width: 1.5,
                    ),
                  ),
                  child: SizedBox.square(
                    dimension: 192,
                    child: QrImageView(data: _qrData!),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Quét mã bằng ứng dụng MoMo',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
              if (_webUrl != null || !kIsWeb && _appUrl != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _momo,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _openMomo,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: const Text('Mở MoMo'),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.momoSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _notice ??
                      (_qrData == null
                          ? 'Đang chờ MoMo cung cấp thông tin thanh toán.'
                          : 'Đang chờ MoMo xác nhận'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _momo,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}
