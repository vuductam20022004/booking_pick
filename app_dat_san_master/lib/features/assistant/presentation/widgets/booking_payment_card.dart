import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../booking/data/models/booking_payment.dart';
import '../../../booking/data/payment_repository.dart';
import '../../../booking/presentation/widgets/momo_payment_dialog.dart';

class BookingPaymentCard extends StatefulWidget {
  const BookingPaymentCard({
    super.key,
    required this.bookingId,
    this.bookingDate,
    this.payment,
    this.repository,
  });

  final int bookingId;
  final String? bookingDate;
  final BookingPayment? payment;
  final PaymentRepository? repository;

  @override
  State<BookingPaymentCard> createState() => _BookingPaymentCardState();
}

class _BookingPaymentCardState extends State<BookingPaymentCard> {
  late final PaymentRepository _repository =
      widget.repository ?? PaymentRepository();
  late BookingPayment? _payment = widget.payment;
  bool _paidInDialog = false;
  bool _busy = false;
  String? _error;

  bool get _paid =>
      _paidInDialog || _payment?.status == BookingPaymentStatus.paid;

  Future<void> _refresh({bool checkout = false}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (checkout) {
        final paid = await showDialog<bool>(
          context: context,
          builder: (_) => MomoPaymentDialog(
            bookingId: widget.bookingId,
            repository: _repository,
          ),
        );
        if (!mounted) return;
        _paidInDialog = paid == true;
      }
      final payment = await _repository.bookingPayment(
        widget.bookingId,
        refresh: !checkout,
      );
      if (mounted) setState(() => _payment = payment);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rawDate = _payment?.bookingDate ?? widget.bookingDate;
    final date = rawDate == null ? null : DateTime.tryParse(rawDate);
    final amount = _payment?.amount;
    final screenWidth = MediaQuery.sizeOf(context).width;

    final (String? status, StatusTone tone) = _paid
        ? ('Đã thanh toán qua MoMo', StatusTone.success)
        : switch (_payment?.status) {
            BookingPaymentStatus.pending => (
                'Đang chờ MoMo xác nhận',
                StatusTone.warning,
              ),
            BookingPaymentStatus.failed => (
                'Lần thanh toán trước chưa thành công',
                StatusTone.danger,
              ),
            BookingPaymentStatus.unpaid => (
                'Chưa thanh toán qua MoMo',
                StatusTone.momo,
              ),
            _ => (null, StatusTone.neutral),
          };
    final canPay = !_paid && (_payment?.momoAvailable ?? true);

    return Padding(
      padding: EdgeInsets.only(
        top: 6,
        bottom: 8,
        left: screenWidth < 380 ? 0 : 36,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 475),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(
              color: _paid ? const Color(0xFFA7F3D0) : AppColors.border,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: _paid ? AppColors.successSoft : AppColors.momoSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      _paid
                          ? Icons.check_circle_outline_rounded
                          : Icons.receipt_long_outlined,
                      size: 18,
                      color: _paid ? AppColors.success : AppColors.momo,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Đơn #${widget.bookingId}${date == null ? '' : ' · ${DateFormat('dd/MM/yyyy').format(date)}'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ],
              ),
              if (amount != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    NumberFormat.currency(
                      locale: 'vi_VN',
                      symbol: '₫',
                      decimalDigits: 0,
                    ).format(amount),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              if (status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: StatusPill(label: status, tone: tone),
                ),
              if (!_paid && !canPay)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Đơn này hiện chưa thể thanh toán qua MoMo.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
              if (!_paid) ...[
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (canPay)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.momo,
                          foregroundColor: Colors.white,
                        ),
                        onPressed:
                            _busy ? null : () => _refresh(checkout: true),
                        icon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _payment?.status == BookingPaymentStatus.pending
                              ? 'Tiếp tục với MoMo'
                              : 'Thanh toán MoMo',
                        ),
                      ),
                    TextButton(
                      onPressed: _busy ? null : _refresh,
                      child: Text(
                        _busy ? 'Đang kiểm tra…' : 'Kiểm tra trạng thái',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
