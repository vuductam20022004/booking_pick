import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/errors/api_exception.dart';
import '../../data/owner_repository.dart';

class OwnerAddonsReviewsTab extends StatefulWidget {
  const OwnerAddonsReviewsTab({
    super.key,
    required this.repository,
    this.initialClubId,
  });

  final OwnerRepository repository;
  final int? initialClubId;

  @override
  State<OwnerAddonsReviewsTab> createState() => _OwnerAddonsReviewsTabState();
}

class _OwnerAddonsReviewsTabState extends State<OwnerAddonsReviewsTab>
    with SingleTickerProviderStateMixin {
  final _vnd = NumberFormat('#,###', 'vi_VN');
  late final TabController _tabs = TabController(length: 2, vsync: this);

  List<Map<String, dynamic>> _clubs = const [];
  List<Map<String, dynamic>> _addons = const [];
  List<Map<String, dynamic>> _reviews = const [];
  int? _clubId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _clubId = widget.initialClubId;
    _init();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() => _loading = true);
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
      await _loadData();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final addons = _clubId == null
          ? <Map<String, dynamic>>[]
          : await widget.repository.fetchAddons(_clubId!);
      final reviews = await widget.repository.fetchReviews(clubId: _clubId);
      if (!mounted) return;
      setState(() {
        _addons = addons;
        _reviews = reviews;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openAddonDialog({Map<String, dynamic>? addon}) async {
    if (_clubId == null) return;
    final isEdit = addon != null;
    final nameCtrl = TextEditingController(text: (addon?['name'] ?? '').toString());
    final unitCtrl = TextEditingController(text: (addon?['unit'] ?? 'chai').toString());
    final priceCtrl = TextEditingController(
      text: ((addon?['unitPrice'] as num?)?.toInt() ?? 15000).toString(),
    );
    String category = (addon?['category'] ?? 'DRINK').toString();
    bool active = addon == null ? true : addon['active'] == true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(isEdit ? 'Sửa dịch vụ' : 'Thêm dịch vụ đi kèm'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Tên dịch vụ (vd: Nước Revive, Thuê vợt)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'Nhóm dịch vụ'),
                items: const [
                  DropdownMenuItem(value: 'DRINK', child: Text('Đồ uống (DRINK)')),
                  DropdownMenuItem(value: 'FOOD', child: Text('Đồ ăn (FOOD)')),
                  DropdownMenuItem(value: 'EQUIPMENT', child: Text('Dụng cụ (EQUIPMENT)')),
                  DropdownMenuItem(value: 'UTILITY', child: Text('Tiện ích (UTILITY)')),
                  DropdownMenuItem(value: 'COMBO', child: Text('Combo (COMBO)')),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: unitCtrl,
                decoration: const InputDecoration(labelText: 'Đơn vị (chai, bộ, giờ...)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Đơn giá (VNĐ)'),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Đang mở bán'),
                value: active,
                onChanged: (v) => setDialogState(() => active = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final payload = {
        'name': nameCtrl.text.trim(),
        'category': category,
        'unit': unitCtrl.text.trim(),
        'unitPrice': int.tryParse(priceCtrl.text.trim()) ?? 0,
        'active': active,
      };
      try {
        if (isEdit) {
          await widget.repository.updateAddon((addon['id'] as num).toInt(), payload);
        } else {
          await widget.repository.createAddon(_clubId!, payload);
        }
        if (mounted) _loadData();
      } on ApiException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }
    nameCtrl.dispose();
    unitCtrl.dispose();
    priceCtrl.dispose();
  }

  Future<void> _replyReview(Map<String, dynamic> review) async {
    final id = (review['id'] as num).toInt();
    final ctrl = TextEditingController(text: (review['ownerReply'] ?? '').toString());
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Phản hồi đánh giá khách hàng'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Cảm ơn bạn đã đến trải nghiệm sân...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Gửi phản hồi'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved == null || saved.isEmpty) return;
    try {
      await widget.repository.replyReview(id, saved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã gửi phản hồi đánh giá!')),
      );
      _loadData();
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
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            children: [
              Row(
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
                        _loadData();
                      },
                    ),
                  ),
                ],
              ),
              TabBar(
                controller: _tabs,
                labelColor: const Color(0xFF065F46),
                indicatorColor: const Color(0xFF065F46),
                tabs: [
                  Tab(text: 'Dịch vụ đi kèm (${_addons.length})'),
                  Tab(text: 'Đánh giá khách (${_reviews.length})'),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  controller: _tabs,
                  children: [_buildAddonsList(), _buildReviewsList()],
                ),
        ),
      ],
    );
  }

  Widget _buildAddonsList() {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _clubId == null ? null : () => _openAddonDialog(),
        backgroundColor: const Color(0xFF065F46),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm dịch vụ'),
      ),
      body: _addons.isEmpty
          ? const Center(child: Text('Chưa có dịch vụ đi kèm nào cho cơ sở này.'))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 84),
              itemCount: _addons.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final a = _addons[i];
                final active = a['active'] == true;
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${a['name']} (${a['category']})',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_vnd.format((a['unitPrice'] as num?)?.toInt() ?? 0)}đ / ${a['unit']} • ${active ? 'Đang bán' : 'Tạm ngưng'}',
                              style: TextStyle(
                                fontSize: 13,
                                color: active ? const Color(0xFF065F46) : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Sửa',
                        onPressed: () => _openAddonDialog(addon: a),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: 'Xóa',
                        onPressed: () async {
                          await widget.repository.deleteAddon((a['id'] as num).toInt());
                          if (mounted) _loadData();
                        },
                        icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.error),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildReviewsList() {
    if (_reviews.isEmpty) {
      return const Center(child: Text('Chưa có đánh giá nào từ khách hàng.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _reviews.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final r = _reviews[i];
        final stars = (r['soSao'] as num?)?.toInt() ?? 5;
        final reply = (r['ownerReply'] ?? '').toString();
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
                    (r['reviewerName'] ?? 'Khách hàng').toString(),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  Text(
                    '★' * stars,
                    style: const TextStyle(color: Color(0xFFD97706), fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text((r['binhLuan'] ?? '').toString()),
              if (reply.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Phản hồi của Chủ sân: $reply',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF065F46)),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _replyReview(r),
                  icon: const Icon(Icons.reply_rounded, size: 17),
                  label: Text(reply.isEmpty ? 'Phản hồi' : 'Sửa phản hồi'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
