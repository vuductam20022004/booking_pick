import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/owner_repository.dart';

class OwnerPricingTab extends StatefulWidget {
  const OwnerPricingTab({
    super.key,
    required this.repository,
    this.initialClubId,
  });

  final OwnerRepository repository;
  final int? initialClubId;

  @override
  State<OwnerPricingTab> createState() => _OwnerPricingTabState();
}

class _OwnerPricingTabState extends State<OwnerPricingTab> {
  final _vnd = NumberFormat('#,###', 'vi_VN');
  List<Map<String, dynamic>> _clubs = const [];
  List<Map<String, dynamic>> _fields = const [];
  int? _clubId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clubId = widget.initialClubId;
    _init();
  }

  Future<void> _init() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final clubs = await widget.repository.fetchClubs();
      if (!mounted) return;
      int? selected = _clubId;
      if (selected == null || !clubs.any((c) => c['id'] == selected)) {
        selected = clubs.isNotEmpty ? (clubs.first['id'] as num).toInt() : null;
      }
      setState(() {
        _clubs = clubs;
        _clubId = selected;
      });
      if (selected != null) {
        await _loadPricing(selected);
      } else {
        setState(() => _loading = false);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _loadPricing(int clubId) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pricing = await widget.repository.fetchPricing(clubId);
      if (!mounted) return;
      setState(() {
        _fields = pricing;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _addField() async {
    if (_clubId == null) return;
    final nameCtrl = TextEditingController();
    final rangeCtrl = TextEditingController(text: '05:00 - 23:00');
    final priceCtrl = TextEditingController(text: '120000');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm sân con mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên sân con (vd: Sân 3, Sân VIP)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: rangeCtrl,
              decoration: const InputDecoration(labelText: 'Khung giờ đầu tiên (HH:mm - HH:mm)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Đơn giá / 30 phút (VNĐ)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Thêm sân')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await widget.repository.addField(
          _clubId!,
          fieldName: nameCtrl.text.trim(),
          timeRange: rangeCtrl.text.trim(),
          price: int.tryParse(priceCtrl.text.trim()) ?? 120000,
        );
        if (mounted) _loadPricing(_clubId!);
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    nameCtrl.dispose();
    rangeCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _openSlotDialog({
    required int sanFieldId,
    Map<String, dynamic>? slot,
  }) async {
    if (_clubId == null) return;
    final isEdit = slot != null;
    final rangeCtrl = TextEditingController(
      text: (slot?['timeRange'] ?? '17:00 - 22:00').toString(),
    );
    final priceCtrl = TextEditingController(
      text: ((slot?['price'] as num?)?.toInt() ?? 150000).toString(),
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Sửa khung giá' : 'Thêm khung giá mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: rangeCtrl,
              decoration: const InputDecoration(labelText: 'Khung giờ (HH:mm - HH:mm)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Giá / 30 phút (VNĐ)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
        ],
      ),
    );
    if (ok == true) {
      final price = int.tryParse(priceCtrl.text.trim()) ?? -1;
      try {
        if (isEdit) {
          await widget.repository.updateTimeSlot(
            (slot['timeSlotId'] as num).toInt(),
            timeRange: rangeCtrl.text.trim(),
            price: price,
          );
        } else {
          await widget.repository.addTimeSlot(
            _clubId!,
            sanFieldId: sanFieldId,
            timeRange: rangeCtrl.text.trim(),
            price: price,
          );
        }
        if (mounted) _loadPricing(_clubId!);
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    rangeCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _deleteSlot(int timeSlotId) async {
    try {
      await widget.repository.deleteTimeSlot(timeSlotId);
      if (mounted && _clubId != null) _loadPricing(_clubId!);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Text('Cơ sở:', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButton<int>(
                  isExpanded: true,
                  value: _clubId,
                  items: _clubs
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: (c['id'] as num).toInt(),
                          child: Text(
                            (c['nameSan'] ?? '').toString(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _clubId = v);
                    _loadPricing(v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _clubId == null ? null : _addField,
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF065F46)),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Thêm sân con'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(child: Text(_error!))
                  : _fields.isEmpty
                      ? const Center(child: Text('Cơ sở này chưa có sân con hoặc bảng giá nào.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _fields.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (_, i) {
                            final f = _fields[i];
                            final sanFieldId = (f['sanFieldId'] as num).toInt();
                            final slots = (f['timeSlots'] as List? ?? const [])
                                .whereType<Map>()
                                .map((e) => Map<String, dynamic>.from(e))
                                .toList();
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
                                        (f['fieldName'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15.5,
                                        ),
                                      ),
                                      const Spacer(),
                                      TextButton.icon(
                                        onPressed: () => _openSlotDialog(sanFieldId: sanFieldId),
                                        icon: const Icon(Icons.add_rounded, size: 17),
                                        label: const Text('Thêm khung giá'),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 16),
                                  if (slots.isEmpty)
                                    const Text('Chưa cấu hình khung giá.')
                                  else
                                    ...slots.map(
                                      (s) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(Icons.schedule_rounded, size: 18),
                                        title: Text(
                                          (s['timeRange'] ?? '').toString(),
                                          style: const TextStyle(fontWeight: FontWeight.w700),
                                        ),
                                        subtitle: Text(
                                          '${_vnd.format((s['price'] as num?)?.toInt() ?? 0)}đ / 30 phút',
                                          style: const TextStyle(
                                            color: Color(0xFF065F46),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Sửa',
                                              onPressed: () => _openSlotDialog(
                                                sanFieldId: sanFieldId,
                                                slot: s,
                                              ),
                                              icon: const Icon(Icons.edit_outlined, size: 18),
                                            ),
                                            IconButton(
                                              tooltip: 'Xóa',
                                              onPressed: () => _deleteSlot(
                                                (s['timeSlotId'] as num).toInt(),
                                              ),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                                color: AppColors.error,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
