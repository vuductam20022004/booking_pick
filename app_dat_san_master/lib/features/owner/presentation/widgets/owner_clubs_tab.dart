import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/owner_repository.dart';

class OwnerClubsTab extends StatefulWidget {
  const OwnerClubsTab({
    super.key,
    required this.repository,
    required this.onManagePricing,
    required this.onManageAddons,
    required this.onViewBookings,
  });

  final OwnerRepository repository;
  final void Function(int clubId) onManagePricing;
  final void Function(int clubId) onManageAddons;
  final void Function(int clubId) onViewBookings;

  @override
  State<OwnerClubsTab> createState() => _OwnerClubsTabState();
}

class _OwnerClubsTabState extends State<OwnerClubsTab> {
  List<Map<String, dynamic>> _clubs = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repository.fetchClubs();
      if (!mounted) return;
      setState(() {
        _clubs = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Không tải được danh sách cơ sở.'; _loading = false; });
    }
  }

  Future<void> _openClubDialog({Map<String, dynamic>? club}) async {
    final isEdit = club != null;
    final nameCtrl = TextEditingController(text: (club?['nameSan'] ?? '').toString());
    final addrCtrl = TextEditingController(text: (club?['diaChi'] ?? '').toString());
    final hoursCtrl = TextEditingController(text: (club?['gioMoCua'] ?? '05:00 - 23:00').toString());
    final hotlineCtrl = TextEditingController(text: (club?['hotline'] ?? '').toString());
    final amenitiesCtrl = TextEditingController(text: (club?['tienIch'] ?? '').toString());
    final descCtrl = TextEditingController(text: (club?['chuThich'] ?? '').toString());
    final imgCtrl = TextEditingController(text: (club?['images'] ?? '').toString());
    int status = (club?['status'] as num?)?.toInt() ?? 1;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Cập nhật cơ sở sân' : 'Thêm cơ sở sân mới'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Tên cơ sở sân *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'Địa chỉ *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(labelText: 'Giờ mở cửa (vd: 05:00 - 23:00)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: hotlineCtrl,
                    decoration: const InputDecoration(labelText: 'Hotline liên hệ'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amenitiesCtrl,
                    decoration: const InputDecoration(labelText: 'Tiện ích (vd: Wifi, Gửi xe, Nước uống)'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Mô tả / Ghi chú'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: imgCtrl,
                    decoration: const InputDecoration(labelText: 'URL ảnh bìa (tuỳ chọn)'),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang mở cửa hoạt động'),
                    value: status == 1,
                    onChanged: (v) => setDialogState(() => status = v ? 1 : 0),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF065F46)),
              child: Text(isEdit ? 'Lưu thay đổi' : 'Tạo cơ sở'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      final payload = {
        'nameSan': nameCtrl.text.trim(),
        'diaChi': addrCtrl.text.trim(),
        'gioMoCua': hoursCtrl.text.trim(),
        'hotline': hotlineCtrl.text.trim(),
        'tienIch': amenitiesCtrl.text.trim(),
        'chuThich': descCtrl.text.trim(),
        'images': imgCtrl.text.trim(),
        'status': status,
      };
      try {
        if (isEdit) {
          await widget.repository.updateClub((club['id'] as num).toInt(), payload);
        } else {
          await widget.repository.createClub(payload);
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isEdit ? 'Đã cập nhật cơ sở sân.' : 'Đã tạo cơ sở sân mới!')),
        );
        _load();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    nameCtrl.dispose();
    addrCtrl.dispose();
    hoursCtrl.dispose();
    hotlineCtrl.dispose();
    amenitiesCtrl.dispose();
    descCtrl.dispose();
    imgCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openClubDialog(),
        backgroundColor: const Color(0xFF065F46),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Thêm cơ sở'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _clubs.isEmpty
                  ? const Center(
                      child: Text('Bạn chưa có cơ sở sân nào. Bấm "Thêm cơ sở" để bắt đầu!'),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                        itemCount: _clubs.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final c = _clubs[i];
                          final id = (c['id'] as num).toInt();
                          final active = (c['status'] as num?)?.toInt() != 0;
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (c['nameSan'] ?? '').toString(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? const Color(0xFFDCFCE7)
                                            : const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        active ? 'Hoạt động' : 'Tạm đóng',
                                        style: TextStyle(
                                          color: active
                                              ? const Color(0xFF166534)
                                              : const Color(0xFF991B1B),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${c['diaChi'] ?? ''}',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 6,
                                  children: [
                                    Text('Giờ: ${c['gioMoCua'] ?? '—'}', style: const TextStyle(fontSize: 12.5)),
                                    if ((c['hotline'] ?? '').toString().isNotEmpty)
                                      Text('Hotline: ${c['hotline']}', style: const TextStyle(fontSize: 12.5)),
                                    Text('${c['fieldCount']} sân con', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                    Text('${c['activeAddonCount']} dịch vụ', style: const TextStyle(fontSize: 12.5)),
                                    Text('${c['bookingCount']} đơn', style: const TextStyle(fontSize: 12.5)),
                                    if (c['avgRating'] != null)
                                      Text('${c['avgRating']} ★ (${c['reviewCount']})', style: const TextStyle(fontSize: 12.5, color: Color(0xFFD97706))),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: () => _openClubDialog(club: c),
                                      icon: const Icon(Icons.edit_outlined, size: 16),
                                      label: const Text('Sửa thông tin'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => widget.onManagePricing(id),
                                      icon: const Icon(Icons.price_change_outlined, size: 16),
                                      label: const Text('Sân con & Giá'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => widget.onManageAddons(id),
                                      icon: const Icon(Icons.local_cafe_outlined, size: 16),
                                      label: const Text('Dịch vụ'),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => widget.onViewBookings(id),
                                      icon: const Icon(Icons.receipt_long_outlined, size: 16),
                                      label: const Text('Xem đơn'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
