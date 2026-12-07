import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/core/constants/app_assets.dart';
import 'package:app_dat_san_master/features/assistant/presentation/widgets/assistant_panel.dart';
import 'package:app_dat_san_master/features/booking/presentation/screens/slot_picker_screen.dart';
import 'package:app_dat_san_master/features/court/data/court_price_repository.dart';
import 'package:app_dat_san_master/features/court/data/models/price_range.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_price_screen.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_addon_menu.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_location_panel.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/diem_sao_chip.dart';
import 'package:app_dat_san_master/features/review/presentation/providers/review_provider.dart';
import 'package:app_dat_san_master/shared/widgets/app_network_image.dart';
import 'package:app_dat_san_master/shared/widgets/conversation_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class CourtDetailScreen extends StatefulWidget {
  final Map<String, dynamic> court;

  const CourtDetailScreen({super.key, required this.court});

  @override
  State<CourtDetailScreen> createState() => _CourtDetailScreenState();
}

class _CourtDetailScreenState extends State<CourtDetailScreen>
    with SingleTickerProviderStateMixin {
  static const Color _ratingPillGreen = Color(0xFF22B573);
  static const Color _chatPillGreen = Color(0xFF0A6836);
  static const Color _bookGold = Color(0xFFE5B532);
  static const Color _sportChipBg = Color(0xFFEAF3FF);
  static const Color _sportChipFg = Color(0xFF2D76B8);

  static const List<String> _galleryAssets = [
    AppAssets.pickleballHero,
    AppAssets.court1,
    AppAssets.court2,
    AppAssets.court3,
  ];

  static const List<(IconData, String)> _facilities = [
    (Icons.directions_car_outlined, 'Bãi đỗ ôtô & xe máy'),
    (Icons.sports_tennis_rounded, 'Cho thuê vợt & bóng'),
    (Icons.roofing_rounded, 'Mái che thoáng mát'),
    (Icons.local_cafe_outlined, 'Quầy nước & đồ ăn nhẹ'),
    (Icons.checkroom_outlined, 'Phòng thay đồ & tủ khoá'),
    (Icons.lightbulb_outline_rounded, 'Đèn LED chống chói'),
  ];

  late final TabController _tabController;
  late final Future<Map<String, List<PriceRange>>> _pricesFuture;
  final _money = NumberFormat.decimalPattern('vi_VN');

  int _tabIndex = 0;
  bool _favorite = false;
  String? _selectedPriceField;

  int get _courtId => (widget.court['id'] as num?)?.toInt() ?? 0;
  String get _name => widget.court['nameSan']?.toString().trim() ?? 'Tên sân';
  String get _address =>
      widget.court['diaChi']?.toString().trim() ?? 'Đang cập nhật địa chỉ';
  String get _openHours =>
      widget.court['gioMoCua']?.toString().trim() ?? '06:00 - 22:00';
  String get _note => widget.court['chiThich']?.toString().trim() ?? '';
  String? get _coverUrl => widget.court['images']?.toString();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this)
      ..addListener(() {
        if (!_tabController.indexIsChanging && _tabController.index != _tabIndex) {
          setState(() => _tabIndex = _tabController.index);
        }
      });
    _pricesFuture = _loadPrices();
    final reviewProvider = context.read<ReviewProvider>();
    if (_courtId > 0) {
      Future.microtask(() => reviewProvider.fetchReviews(_courtId));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<Map<String, List<PriceRange>>> _loadPrices() async {
    if (_courtId <= 0) return {};
    final rows = await CourtPriceRepository().fetchPrices(_courtId);
    final groups = <String, List<PriceRange>>{};
    for (final row in rows) {
      if (row is! Map<String, dynamic> || row['price'] is! num) continue;
      final band = PriceRange.fromJson(row);
      final field = band.nameField.trim();
      if (field.isEmpty || band.timeRange.trim().isEmpty) continue;
      groups.putIfAbsent(field, () => []).add(band);
    }
    for (final bands in groups.values) {
      bands.sort((a, b) => a.timeRange.trim().compareTo(b.timeRange.trim()));
    }
    return groups;
  }

  void _openBooking() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SlotPickerScreen(
          id: _courtId,
          nameSan: _name,
          diaChi: _address,
        ),
      ),
    );
  }

  void _openPrices() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CourtPriceScreen(
          id: _courtId,
          courtName: _name,
        ),
      ),
    );
  }

  Future<void> _openGoogleMaps() async {
    try {
      if (await launchUrl(
        CourtLocationPanel.googleMapsUrl(_name, _address),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // Fallback thông báo bên dưới nếu không mở được trình duyệt/maps.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Không mở được Google Maps')),
    );
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã sao chép $label')),
    );
  }

  String? get _hotline {
    final match = RegExp(r'\b0\d{8,10}\b').firstMatch(_note);
    return match?.group(0);
  }

  String get _shareLink => 'https://datsan.vn/san/$_courtId';

  void _selectTab(int index) {
    _tabController.animateTo(index);
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final reviewProvider = context.watch<ReviewProvider>();
    final isDesktop = AppBreakpoints.isDesktop(context);

    final reviewCount = reviewProvider.reviews.isNotEmpty
        ? reviewProvider.reviews.length
        : DiemSaoChip.soLuotDanhGia(widget.court);
    final ratingScore = reviewProvider.reviews.isNotEmpty
        ? reviewProvider.averageRating
        : (DiemSaoChip.diem(widget.court) ?? 0);
    final ratingText = reviewCount > 0
        ? '${ratingScore == ratingScore.roundToDouble() ? ratingScore.toStringAsFixed(0) : ratingScore.toStringAsFixed(1)} ($reviewCount đánh giá)'
        : 'Chưa có đánh giá';

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeaderSection(
              context,
              isDesktop: isDesktop,
              ratingText: ratingText,
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  bottom: BorderSide(color: AppColors.border),
                ),
              ),
              child: ResponsiveCenter(
                maxWidth: 1040,
                heightFactor: 1,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: !isDesktop,
                  tabAlignment:
                      isDesktop ? TabAlignment.fill : TabAlignment.start,
                  labelColor: _ratingPillGreen,
                  unselectedLabelColor: AppColors.textPrimary,
                  indicatorColor: _ratingPillGreen,
                  indicatorWeight: 2.8,
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  onTap: (index) => setState(() => _tabIndex = index),
                  tabs: const [
                    Tab(text: 'Thông tin'),
                    Tab(text: 'Bảng giá'),
                    Tab(text: 'Dịch vụ'),
                    Tab(text: 'Hình ảnh'),
                    Tab(text: 'Đánh giá'),
                  ],
                ),
              ),
            ),
            ColoredBox(
              color: AppColors.background,
              child: ResponsiveCenter(
                maxWidth: 1040,
                heightFactor: 1,
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 24 : 16,
                  18,
                  isDesktop ? 24 : 16,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    switch (_tabIndex) {
                      0 => _buildInfoTab(context),
                      1 => _buildPriceTab(context),
                      2 => _buildServiceTab(context),
                      3 => _buildGalleryTab(context, isDesktop: isDesktop),
                      _ => _buildReviewTab(context, reviewProvider),
                    },
                    const SizedBox(height: 18),
                    CourtLocationPanel(
                      clubId: _courtId,
                      name: _name,
                      address: _address,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: Color(0x0D0F172A),
              blurRadius: 14,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: ResponsiveCenter(
            maxWidth: 1040,
            heightFactor: 1,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _openPrices,
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Bảng giá'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _openBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _chatPillGreen,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.calendar_month_rounded, size: 19),
                    label: const Text('Đặt sân ngay'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection(
    BuildContext context, {
    required bool isDesktop,
    required String ratingText,
  }) {
    final coverHeight = isDesktop ? 268.0 : 215.0;
    final overlapTop = coverHeight - 52;

    return ColoredBox(
      color: AppColors.surface,
      child: ResponsiveCenter(
        maxWidth: 1040,
        heightFactor: 1,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 1. Ảnh bìa phía trên
            ClipRRect(
              borderRadius: isDesktop
                  ? const BorderRadius.vertical(bottom: Radius.circular(20))
                  : BorderRadius.zero,
              child: SizedBox(
                height: coverHeight,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      onTap: _coverUrl != null && _coverUrl!.isNotEmpty
                          ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ImagePreviewScreen(imageUrl: _coverUrl!),
                                ),
                              )
                          : null,
                      child: AppNetworkImage(
                        url: _coverUrl,
                        width: double.infinity,
                        height: coverHeight,
                      ),
                    ),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x52000000),
                            Colors.transparent,
                            Color(0x66000000),
                          ],
                        ),
                      ),
                    ),
                    // Hàng nút top bar trên ảnh bìa
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                          child: Row(
                            children: [
                              _CircleHeaderButton(
                                tooltip: 'Quay lại',
                                icon: Icons.arrow_back_rounded,
                                onPressed: () => Navigator.pop(context),
                              ),
                              const Spacer(),
                              _CircleHeaderButton(
                                tooltip: 'Chỉ đường',
                                icon: Icons.alt_route_rounded,
                                onPressed: _openGoogleMaps,
                              ),
                              const SizedBox(width: 8),
                              _CircleHeaderButton(
                                tooltip: _favorite ? 'Bỏ yêu thích' : 'Yêu thích',
                                icon: _favorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                iconColor: _favorite
                                    ? AppColors.error
                                    : AppColors.primaryDeep,
                                onPressed: () =>
                                    setState(() => _favorite = !_favorite),
                              ),
                              const SizedBox(width: 10),
                              _QuickBookGoldButton(onPressed: _openBooking),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Thẻ thông tin trắng chồng lên ảnh bìa + 2 nút pill nổi
            Padding(
              padding: EdgeInsets.fromLTRB(
                isDesktop ? 24 : 14,
                overlapTop,
                isDesktop ? 24 : 14,
                16,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  // Thẻ thông tin sân trắng có đổ bóng
                  Container(
                    margin: const EdgeInsets.only(top: 22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppColors.elevatedShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Logo + Tên sân + Badge Pickleball
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 30, 16, 14),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.border),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: _coverUrl != null &&
                                        _coverUrl!.trim().isNotEmpty
                                    ? AppNetworkImage(
                                        url: _coverUrl,
                                        width: 54,
                                        height: 54,
                                      )
                                    : ConversationAvatar(
                                        name: _name,
                                        radius: 27,
                                        foreground: AppColors.primaryDeep,
                                        background: AppColors.primarySoft,
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _name,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0A4D2E),
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _sportChipBg,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: const Color(0xFF9AC5F4),
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.sports_tennis_rounded,
                                                size: 13.5,
                                                color: _sportChipFg,
                                              ),
                                              SizedBox(width: 5),
                                              Text(
                                                'Pickleball',
                                                style: TextStyle(
                                                  color: _sportChipFg,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                        // 3 dòng Địa chỉ / Giờ mở cửa / Liên hệ
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ClubMetaRow(
                                icon: Icons.location_on_rounded,
                                child: Text(
                                  _address,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF144D32),
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              _ClubMetaRow(
                                icon: Icons.access_time_filled_rounded,
                                child: Text(
                                  _openHours,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF144D32),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              _ClubMetaRow(
                                icon: Icons.phone_rounded,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_hotline != null)
                                      InkWell(
                                        onTap: () => _copyText(
                                          _hotline!,
                                          'số hotline $_hotline',
                                        ),
                                        child: Text.rich(
                                          TextSpan(
                                            children: [
                                              const TextSpan(
                                                text: 'Liên hệ',
                                                style: TextStyle(
                                                  color: _ratingPillGreen,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              TextSpan(
                                                text:
                                                    ' - Hotline: $_hotline ($_openHours)',
                                                style: const TextStyle(
                                                  color: Color(0xFF144D32),
                                                ),
                                              ),
                                            ],
                                          ),
                                          style: const TextStyle(fontSize: 14),
                                        ),
                                      )
                                    else
                                      Text.rich(
                                        TextSpan(
                                          children: [
                                            const TextSpan(
                                              text: 'Liên hệ',
                                              style: TextStyle(
                                                color: _ratingPillGreen,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            TextSpan(
                                              text:
                                                  ' - Hỗ trợ đặt lịch ($_openHours)',
                                              style: const TextStyle(
                                                color: Color(0xFF144D32),
                                              ),
                                            ),
                                          ],
                                        ),
                                        style: const TextStyle(fontSize: 14),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2 nút Pill nổi đè mép trên của thẻ trắng
                  Positioned(
                    top: 0,
                    left: 12,
                    right: 12,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _FloatingActionPill(
                          color: _ratingPillGreen,
                          icon: Icons.star_rounded,
                          label: ratingText,
                          onTap: () => _selectTab(4),
                        ),
                        _FloatingActionPill(
                          color: _chatPillGreen,
                          icon: Icons.chat_bubble_outline_rounded,
                          label: 'Chat với sân',
                          onTap: () => AssistantPanel.open(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- TAB 1: THÔNG TIN ----------------
  Widget _buildInfoTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Liên kết & Ghi chú (phong cách Alobo gọn sạch)
        SurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Link đặt lịch online',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _shareLink,
                      style: const TextStyle(
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFF14532D),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sao chép liên kết',
                    onPressed: () => _copyText(_shareLink, 'link đặt lịch'),
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 20,
                      color: Color(0xFF14532D),
                    ),
                  ),
                ],
              ),
              if (_note.isNotEmpty) ...[
                const Divider(height: 22),
                const Text(
                  'Giới thiệu & Lưu ý của sân',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0A4D2E),
                  ),
                ),
                const SizedBox(height: 8),
                RichText(
                  text: TextSpan(
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                    children: _buildTextWithPhoneUnderline(_note),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Tiện ích nổi bật
        SurfaceCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tiện ích nổi bật',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in _facilities)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.$1,
                            size: 17,
                            color: AppColors.primaryDark,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            item.$2,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- TAB 2: BẢNG GIÁ ----------------
  Widget _buildPriceTab(BuildContext context) {
    return FutureBuilder<Map<String, List<PriceRange>>>(
      future: _pricesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return SurfaceCard(
            child: Column(
              children: [
                const Text('Không tải được bảng giá sân.'),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _openPrices,
                  child: const Text('Mở trang bảng giá'),
                ),
              ],
            ),
          );
        }
        final groups = snapshot.data ?? {};
        if (groups.isEmpty) {
          return const SurfaceCard(
            child: Text(
              'Sân chưa công bố bảng giá.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Đơn giá mỗi 30 phút',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _openPrices,
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Xem toàn màn hình'),
                ),
              ],
            ),
            if (groups.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Tất cả'),
                    selected: _selectedPriceField == null,
                    onSelected: (_) =>
                        setState(() => _selectedPriceField = null),
                  ),
                  for (final field in groups.keys)
                    ChoiceChip(
                      label: Text(field),
                      selected: _selectedPriceField == field,
                      onSelected: (_) =>
                          setState(() => _selectedPriceField = field),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            for (final entry in groups.entries)
              if (_selectedPriceField == null ||
                  _selectedPriceField == entry.key)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SurfaceCard(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Sân ${entry.key}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final band in entry.value) ...[
                          const Divider(height: 14),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.schedule_rounded,
                                  size: 16,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    band.timeRange.replaceAll(
                                      RegExp(r'\s*-\s*'),
                                      ' – ',
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_money.format(band.price)} đ',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryDark,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  // ---------------- TAB 3: DỊCH VỤ ----------------
  Widget _buildServiceTab(BuildContext context) {
    return CourtAddonMenu(
      key: ValueKey(_courtId),
      clubId: _courtId,
    );
  }

  // ---------------- TAB 4: HÌNH ẢNH ----------------
  Widget _buildGalleryTab(BuildContext context, {required bool isDesktop}) {
    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Không gian sân',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: isDesktop ? 4 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.35,
            ),
            itemCount: _galleryAssets.length,
            itemBuilder: (_, index) {
              final asset = _galleryAssets[index];
              return ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(asset, fit: BoxFit.cover),
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------- TAB 5: ĐÁNH GIÁ ----------------
  Widget _buildReviewTab(BuildContext context, ReviewProvider reviewProvider) {
    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Đánh giá từ người chơi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (reviewProvider.reviews.isNotEmpty)
                StatusPill(
                  label: '${reviewProvider.averageRating.toStringAsFixed(1)} ★',
                  tone: StatusTone.warning,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (reviewProvider.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (reviewProvider.reviews.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Chưa có đánh giá nào cho sân này.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < reviewProvider.reviews.length; i++) ...[
                  if (i > 0) const Divider(height: 18),
                  _ReviewTile(review: reviewProvider.reviews[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _CircleHeaderButton extends StatelessWidget {
  const _CircleHeaderButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconColor = AppColors.primaryDeep,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: iconColor, size: 21),
      ),
    );
  }
}

class _QuickBookGoldButton extends StatelessWidget {
  const _QuickBookGoldButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _CourtDetailScreenState._bookGold,
      borderRadius: BorderRadius.circular(12),
      elevation: 2,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Text(
            'Đặt lịch',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 14.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingActionPill extends StatelessWidget {
  const _FloatingActionPill({
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(999),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 7),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClubMetaRow extends StatelessWidget {
  const _ClubMetaRow({required this.icon, required this.child});

  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 19, color: const Color(0xFF0A6836)),
        ),
        const SizedBox(width: 10),
        Expanded(child: child),
      ],
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final dynamic review;

  @override
  Widget build(BuildContext context) {
    final name = (review.fullName as String?)?.trim();
    final displayName =
        (name == null || name.isEmpty) ? 'Người dùng ẩn danh' : name;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConversationAvatar(
          name: displayName,
          foreground: AppColors.primaryDark,
          background: AppColors.primarySoft,
          radius: 19,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  RatingBarIndicator(
                    rating: (review.rating as num).toDouble(),
                    itemBuilder: (_, __) => const Icon(
                      Icons.star_rounded,
                      color: AppColors.accent,
                    ),
                    itemCount: 5,
                    itemSize: 16,
                  ),
                ],
              ),
              if ((review.comment as String).trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  review.comment as String,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Hiển thị ảnh phóng to toàn màn hình (được dùng bởi cả `CourtDetailScreen` và `BookingProposalCard`).
class ImagePreviewScreen extends StatelessWidget {
  final String imageUrl;

  const ImagePreviewScreen({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: Hero(
          tag: imageUrl,
          child: InteractiveViewer(
            child: AppNetworkImage(url: imageUrl, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

List<TextSpan> _buildTextWithPhoneUnderline(String text) {
  final regex = RegExp(r'(\d{9,11})');
  final spans = <TextSpan>[];
  int start = 0;

  for (final match in regex.allMatches(text)) {
    if (match.start > start) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
    }
    spans.add(
      TextSpan(
        text: match.group(0),
        style: const TextStyle(
          color: AppColors.primaryDark,
          decoration: TextDecoration.underline,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    start = match.end;
  }

  if (start < text.length) {
    spans.add(TextSpan(text: text.substring(start)));
  }
  return spans;
}
