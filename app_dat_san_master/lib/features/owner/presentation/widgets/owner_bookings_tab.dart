import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/owner_repository.dart';

class OwnerBookingsTab extends StatefulWidget {
  const OwnerBookingsTab({
    super.key,
    required this.repository,
    this.initialClubId,
  });

  final OwnerRepository repository;
  final int? initialClubId;

  @override
  State<OwnerBookingsTab> createState() => _OwnerBookingsTabState();
}

class _OwnerBookingsTabState extends State<OwnerBookingsTab> {
  final _vnd = NumberFormat('#,###', 'vi_VN');
  final _searchCtrl = TextEditingController();

  List<Map<String, dynamic>> _clubs = const [];
  List<Map<String, dynamic>> _bookings = const [];
  int? _selectedClubId;
  DateTime? _selectedDate;
  String _selectedStatus = 'ALL';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedClubId = widget.initialClubId;
    _init();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final clubs = await widget.repository.fetchClubs();
      if (!mounted) return;
      setState(() => _clubs = clubs);
    } catch (_) {}
    await _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repository.fetchBookings(
        clubId: _selectedClubId,
        date: _selectedDate == null
            ? null
            : DateFormat('yyyy-MM-dd').format(_selectedDate!),
        status: _selectedStatus,
      );
      if (!mounted) return;
      setState(() {
        _bookings = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Không tải được danh sách đơn.'; _loading = false; });
    }
  }

  Future<void> _checkIn(int id) async {
    try {
      await widget.repository.checkInBooking(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã check-in đơn #$id')),
      );
      _loadBookings();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _cancel(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hủy đơn #$id?'),
        content: const Text(
          'Khung giờ của đơn này sẽ được giải phóng ngay lập tức trên lưới đặt sân.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Đóng')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Hủy đơn'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repository.cancelBooking(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã hủy đơn #$id và nhả khung giờ trống.')),
      );
      _loadBookings();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _editNote(Map<String, dynamic> booking) async {
    final id = (booking['id'] as num).toInt();
    final ctrl = TextEditingController(text: (booking['ownerNote'] ?? '').toString());
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ghi chú nội bộ đơn #$id'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Nhập ghi chú cho nhân viên sân...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null) return;
    try {
      await widget.repository.updateBookingNote(id, saved);
      if (!mounted) return;
      _loadBookings();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return _bookings;
    return _bookings.where((b) {
      final id = '#${b['id']}';
      final name = (b['customerName'] ?? '').toString().toLowerCase();
      final phone = (b['customerPhone'] ?? '').toString().toLowerCase();
      final club = (b['clubName'] ?? '').toString().toLowerCase();
      return id.contains(q) || name.contains(q) || phone.contains(q) || club.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 220,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Tìm mã #ID, tên/SĐT khách...',
                    prefixIcon: Icon(Icons.search, size: 18),
                    isDense: true,
                  ),
                ),
              ),
              DropdownButton<int?>(
                value: _clubs.any((c) => c['id'] == _selectedClubId) ? _selectedClubId : null,
                hint: const Text('Tất cả cơ sở'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Tất cả cơ sở')),
                  ..._clubs.map(
                    (c) => DropdownMenuItem<int?>(
                      value: (c['id'] as num).toInt(),
                      child: Text(
                        (c['nameSan'] ?? '').toString(),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) {
                  setState(() => _selectedClubId = v);
                  _loadBookings();
                },
              ),
              DropdownButton<String>(
                value: _selectedStatus,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('Mọi trạng thái')),
                  DropdownMenuItem(value: 'CONFIRMED', child: Text('Đã xác nhận')),
                  DropdownMenuItem(value: 'PENDING_PAYMENT', child: Text('Chờ thanh toán')),
                  DropdownMenuItem(value: 'CANCELLED', child: Text('Đã hủy')),
                  DropdownMenuItem(value: 'EXPIRED', child: Text('Hết hạn giữ chỗ')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _selectedStatus = v);
                  _loadBookings();
                },
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2028),
                  );
                  if (picked != null) {
                    setState(() => _selectedDate = picked);
                    _loadBookings();
                  }
                },
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text(
                  _selectedDate == null
                      ? 'Chọn ngày'
                      : DateFormat('dd/MM/yyyy').format(_selectedDate!),
                ),
              ),
              if (_selectedDate != null)
                IconButton(
                  tooltip: 'Bỏ lọc ngày',
                  onPressed: () {
                    setState(() => _selectedDate = null);
                    _loadBookings();
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              IconButton(
                tooltip: 'Làm mới',
                onPressed: _loadBookings,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!))
                  : items.isEmpty
                      ? const Center(child: Text('Không có đơn đặt nào khớp bộ lọc.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) => _buildBookingCard(items[i]),
                        ),
        ),
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final id = (b['id'] as num).toInt();
    final checkedIn = b['checkedIn'] == true;
    final status = (b['bookingStatus'] ?? 'CONFIRMED').toString();
    final canAct = status != 'CANCELLED' && status != 'EXPIRED';
    final slots = (b['slots'] as List? ?? const [])
        .whereType<Map>()
        .map((s) => '${s['fieldId']} (${s['timeStart']}–${s['timeEnd']})')
        .join(', ');
    final note = (b['ownerNote'] ?? '').toString();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Đơn #$id • ${b['clubName']}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const Spacer(),
              _StatusBadge(status: status, checkedIn: checkedIn),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Khách: ${b['customerName']} ${(b['customerPhone'] ?? '').toString().isNotEmpty ? '(${b['customerPhone']})' : ''}',
            style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Ngày ${b['bookingDate']} • $slots',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Tổng tiền: ${_vnd.format((b['totalPrice'] as num?)?.toInt() ?? 0)}đ '
            '• Thanh toán: ${b['paymentMethod'] ?? 'LATER'} '
            '${b['paymentStatus'] != null ? '(${b['paymentStatus']})' : ''}',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF065F46),
            ),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('Ghi chú: $note', style: const TextStyle(fontSize: 12.5)),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canAct && !checkedIn)
                FilledButton.icon(
                  onPressed: () => _checkIn(id),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF065F46),
                  ),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                  label: const Text('Check-in khách'),
                ),
              OutlinedButton.icon(
                onPressed: () => _editNote(b),
                icon: const Icon(Icons.edit_note_rounded, size: 17),
                label: const Text('Ghi chú'),
              ),
              if (canAct)
                OutlinedButton.icon(
                  onPressed: () => _cancel(id),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                  icon: const Icon(Icons.cancel_outlined, size: 17),
                  label: const Text('Hủy đơn'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.checkedIn});

  final String status;
  final bool checkedIn;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = checkedIn
        ? ('Đã check-in', const Color(0xFFDCFCE7), const Color(0xFF166534))
        : switch (status) {
            'PENDING_PAYMENT' => (
                'Chờ thanh toán',
                const Color(0xFFFEF3C7),
                const Color(0xFF92400E),
              ),
            'CANCELLED' => (
                'Đã hủy',
                const Color(0xFFFEE2E2),
                const Color(0xFF991B1B),
              ),
            'EXPIRED' => (
                'Hết hạn',
                const Color(0xFFE2E8F0),
                const Color(0xFF475569),
              ),
            _ => (
                'Đã xác nhận',
                const Color(0xFFDBEAFE),
                const Color(0xFF1E40AF),
              ),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}
