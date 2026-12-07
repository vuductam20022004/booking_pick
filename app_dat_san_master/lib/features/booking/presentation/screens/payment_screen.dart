import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/routes/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../../court/data/court_addon_repository.dart';
import '../../data/booking_repository.dart';
import '../../data/models/booking.dart';
import '../../data/models/booking_detail.dart';
import '../../data/models/booking_services.dart';
import '../widgets/momo_payment_dialog.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.idSan,
    required this.selectedDate,
    required this.selectedSlots,
    required this.courts,
    required this.timeSlots,
    required this.nameSan,
    required this.diaChi,
    required this.phone,
    this.bookingRepository,
    this.addonRepository,
  });

  final int idSan;
  final DateTime selectedDate;
  final Set<Offset> selectedSlots;
  final List<String> courts;
  final List<String> timeSlots;
  final String nameSan;
  final String diaChi;
  final String phone;
  final BookingRepository? bookingRepository;
  final CourtAddonRepository? addonRepository;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const _maxDistinct = 20;
  static const _maxQuantity = 20;
  final _money = NumberFormat.decimalPattern('vi_VN');
  final _quantities = <int, int>{};

  late final _bookings = widget.bookingRepository ?? BookingRepository();
  late final _addons = widget.addonRepository ?? CourtAddonRepository();
  late final _date = DateFormat('yyyy-MM-dd').format(widget.selectedDate);
  late final _details = widget.selectedSlots
      .map((slot) {
        final start = widget.timeSlots[slot.dy.toInt()];
        final end = DateTime.parse(
          '2000-01-01 $start:00',
        ).add(const Duration(minutes: 30));
        return BookingDetail(
          fieldId: widget.courts[slot.dx.toInt()],
          timeStart: start,
          timeEnd: DateFormat('HH:mm').format(end),
          price: 0,
        );
      })
      .toList(growable: false);

  List<CourtAddon>? _menu;
  String? _menuError;
  String _payment = 'LATER';
  BookingQuote? _quote;
  String? _quoteError;
  String? _bookingMessage;
  int _quoteRequest = 0;
  bool _submitting = false;
  String? _idempotencyKey;
  Booking? _pendingBooking;
  BookingReceipt? _receipt;

  bool get _locked => _submitting || _idempotencyKey != null;
  List<AddonSelection> get _services => [
    for (final entry in _quantities.entries)
      AddonSelection(entry.key, entry.value),
  ];

  @override
  void initState() {
    super.initState();
    _loadMenu();
    _refreshQuote();
  }

  Future<void> _loadMenu({bool reprice = true}) async {
    setState(() => _menuError = null);
    try {
      final menu = await _addons.menu(widget.idSan);
      if (!mounted) return;
      final ids = menu.map((item) => item.id).toSet();
      final previousCount = _quantities.length;
      setState(() {
        _menu = menu;
        _quantities.removeWhere((id, _) => !ids.contains(id));
      });
      if (reprice && previousCount != _quantities.length) await _refreshQuote();
    } catch (_) {
      if (!mounted) return;
      setState(() => _menuError = 'Không tải được dịch vụ của sân.');
    }
  }

  Future<void> _refreshQuote() async {
    final request = ++_quoteRequest;
    final selected = _services;
    setState(() {
      _quote = null;
      _quoteError = null;
    });
    try {
      final quote = await _bookings.quote(
        clubId: widget.idSan,
        bookingDate: _date,
        details: _details.map((detail) => detail.toJson()).toList(),
        services: selected,
      );
      if (!mounted || request != _quoteRequest) return;
      setState(() => _quote = quote);
    } catch (error) {
      if (!mounted || request != _quoteRequest) return;
      setState(() {
        _quoteError =
            error is ApiException ? error.message : 'Không tải được báo giá.';
      });
    }
  }

  void _changeQuantity(int id, int quantity) {
    setState(() {
      if (quantity == 0) {
        _quantities.remove(id);
      } else {
        _quantities[id] = quantity;
      }
      _bookingMessage = null;
    });
    _refreshQuote();
  }

  Future<void> _confirm() async {
    final quote = _quote;
    if (quote == null || _submitting) return;
    setState(() {
      _submitting = true;
      _bookingMessage = null;
    });
    try {
      if (_receipt == null) {
        _idempotencyKey ??=
            'bk-${DateTime.now().microsecondsSinceEpoch}-${widget.idSan}';
        _pendingBooking ??= Booking(
          clubId: widget.idSan,
          bookingDate: _date,
          totalHour: quote.totalHour,
          totalPrice: quote.totalPrice,
          paymentMethod: _payment,
          details: _details,
          services: _services,
          expectedTotalPrice: quote.totalPrice,
        );
        _receipt = await _bookings.submitBooking(
          _pendingBooking!,
          idempotencyKey: _idempotencyKey!,
        );
      }
      if (!mounted) return;
      if (_payment == 'MOMO') {
        final receipt = _receipt!;
        final paid = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (_) => MomoPaymentDialog(bookingId: receipt.id),
        );
        if (!mounted) return;
        if (paid != true) {
          setState(
            () => _bookingMessage =
                'Đơn #${receipt.id} đã lưu. Bạn có thể tiếp tục thanh toán.',
          );
          return;
        }
      }
      await _finish();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.code == '1014' || error.code == '1015') {
        _idempotencyKey = null;
        _pendingBooking = null;
        await _loadMenu(reprice: false);
        if (!mounted) return;
        await _refreshQuote();
        if (!mounted) return;
      }
      setState(() => _bookingMessage = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _finish() async {
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Đặt sân thành công'),
        content: Text('Đơn #${_receipt!.id} đã được ghi nhận.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Xong'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
  }

  String _vnd(int amount) => '${_money.format(amount)} đ';

  @override
  Widget build(BuildContext context) {
    final quote = _quote;
    return Scaffold(
      appBar: AppBar(title: const Text('Thanh toán')),
      body: ResponsiveCenter(
        maxWidth: 740,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            SurfaceCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.nameSan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        label: '$_date · ${_details.length} khung giờ',
                        tone: StatusTone.brand,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.diaChi} · ${widget.phone}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final slot in _details)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            '${slot.fieldId} · ${slot.timeStart}–${slot.timeEnd}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dịch vụ đi kèm',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  if (_menuError != null)
                    _retryTile(_menuError!, _loadMenu)
                  else if (_menu == null)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: LinearProgressIndicator(),
                    )
                  else if (_menu!.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Sân chưa có dịch vụ đặt trước.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    for (var i = 0; i < _menu!.length; i++) ...[
                      if (i > 0) const Divider(height: 8),
                      _serviceTile(_menu![i]),
                    ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_bookingMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _bookingMessage!,
                          style: const TextStyle(
                            color: Color(0xFF991B1B),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_quoteError != null)
              SurfaceCard(child: _retryTile(_quoteError!, _refreshQuote))
            else if (quote == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: LinearProgressIndicator(),
              )
            else
              SurfaceCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _amountRow('Tiền sân', quote.courtTotal),
                    for (final item in quote.services)
                      _amountRow(
                        '${item.name} · ${item.quantity} ${item.unit}',
                        item.lineTotal,
                      ),
                    _amountRow('Tiền dịch vụ', quote.serviceTotal),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    _amountRow('Tổng thanh toán', quote.totalPrice, bold: true),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'LATER',
                  label: Text('Trả sau'),
                  icon: Icon(Icons.payments_outlined, size: 17),
                ),
                ButtonSegment(
                  value: 'BANK',
                  label: Text('Chuyển khoản'),
                  icon: Icon(Icons.account_balance_outlined, size: 17),
                ),
                ButtonSegment(
                  value: 'MOMO',
                  label: Text('MoMo'),
                  icon: Icon(Icons.qr_code_scanner_rounded, size: 17),
                ),
              ],
              selected: {_payment},
              onSelectionChanged: _locked
                  ? null
                  : (value) => setState(() => _payment = value.single),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: ResponsiveCenter(
            maxWidth: 740,
            heightFactor: 1,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: _payment == 'MOMO'
                    ? FilledButton.styleFrom(backgroundColor: AppColors.momo)
                    : null,
                onPressed: quote == null || _submitting ? null : _confirm,
                child: Text(_submitting ? 'Đang xử lý…' : _confirmLabel),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String get _confirmLabel {
    if (_receipt != null) return 'Tiếp tục thanh toán MoMo';
    if (_idempotencyKey != null) return 'Thử gửi lại';
    return _payment == 'MOMO'
        ? 'Đặt sân và thanh toán MoMo'
        : 'Xác nhận đặt sân';
  }

  Widget _serviceTile(CourtAddon item) {
    final quantity = _quantities[item.id] ?? 0;
    final canAdd = quantity < _maxQuantity &&
        (quantity > 0 || _quantities.length < _maxDistinct);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(
        item.name,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        '${item.categoryLabel} · ${_vnd(item.unitPrice)}/${item.unit}',
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Giảm ${item.name}',
            visualDensity: VisualDensity.compact,
            onPressed: _locked || quantity == 0
                ? null
                : () => _changeQuantity(item.id, quantity - 1),
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: 22,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Thêm ${item.name}',
            visualDensity: VisualDensity.compact,
            onPressed: _locked || !canAdd
                ? null
                : () => _changeQuantity(item.id, quantity + 1),
            icon: const Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _retryTile(String message, VoidCallback retry) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(message),
    trailing: TextButton(
      onPressed: _submitting ? null : retry,
      child: const Text('Thử lại'),
    ),
  );

  Widget _amountRow(String label, int amount, {bool bold = false}) {
    final style = bold
        ? const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15.5,
            color: AppColors.primaryDark,
          )
        : const TextStyle(fontSize: 13.5, color: AppColors.textPrimary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(_vnd(amount), style: style),
        ],
      ),
    );
  }
}
