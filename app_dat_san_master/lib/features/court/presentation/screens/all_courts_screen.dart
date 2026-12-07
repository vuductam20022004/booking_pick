import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/court/presentation/providers/court_provider.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_card.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/khoang_cach_chip.dart';
import 'package:app_dat_san_master/shared/widgets/app_shimmer.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

/// Danh sách toàn bộ sân — tự động chuyển từ danh sách dọc (Mobile) sang lưới 2–3 cột (Chrome Web).
class AllCourtsScreen extends StatefulWidget {
  const AllCourtsScreen({
    super.key,
    this.initialQuery = '',
    this.nearby = false,
  });

  final String initialQuery;
  final bool nearby;

  @override
  State<AllCourtsScreen> createState() => _AllCourtsScreenState();
}

class _AllCourtsScreenState extends State<AllCourtsScreen> {
  late final TextEditingController _search;
  late String _query;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.initialQuery);
    _query = _normalized(widget.initialQuery);
    final provider = context.read<CourtProvider>();
    Future.microtask(
      widget.nearby ? provider.fetchCourtsGanToi : provider.fetchCourts,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CourtProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Tất cả sân')),
      body: Column(
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: ResponsiveCenter(
              maxWidth: 1160,
              heightFactor: 1,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onChanged:
                        (value) => setState(() => _query = _normalized(value)),
                    decoration: const InputDecoration(
                      hintText: 'Tìm sân theo tên hoặc địa chỉ',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _ChonCheDo(provider: provider),
                  if (provider.coKhoangCach) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Khoảng cách ước tính theo tọa độ danh mục',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (provider.nhacViTri != null)
            ResponsiveCenter(
              maxWidth: 1160,
              heightFactor: 1,
              child: NhacViTri(
                thongDiep: provider.nhacViTri!,
                onMoCaiDat: provider.moCaiDatViTri,
                onThuLai: () => provider.fetchCourtsGanToi(dungCache: false),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: provider.lamMoi,
              child: _buildBody(context, provider),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, CourtProvider provider) {
    if (provider.isLoading) {
      return ResponsiveCenter(
        maxWidth: 1160,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: 4,
          itemBuilder: (_, __) => const ListCardSkeleton(height: 220),
        ),
      );
    }

    if (provider.hasError) {
      return _scrollable(
        AppErrorView(
          message: provider.errorMessage ?? 'Không tải được danh sách sân.',
          onRetry: provider.lamMoi,
        ),
      );
    }

    final courts = provider.featuredCourts
        .whereType<Map<String, dynamic>>()
        .where(
          (court) =>
              _query.isEmpty ||
              _normalized(
                '${court['nameSan'] ?? ''} ${court['diaChi'] ?? ''}',
              ).contains(_query),
        )
        .toList();

    if (courts.isEmpty) {
      return _scrollable(
        AppEmptyView(
          icon: Icons.sports_tennis,
          message: _query.isNotEmpty
              ? 'Không tìm thấy sân phù hợp.'
              : provider.coKhoangCach
                  ? 'Không có sân nào quanh bạn.\nKéo xuống để tải lại.'
                  : 'Chưa có sân nào.\nKéo xuống để tải lại.',
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final effectiveWidth =
            constraints.maxWidth > 1160 ? 1160.0 : constraints.maxWidth;
        final columns = AppBreakpoints.courtColumns(effectiveWidth);

        if (columns == 1) {
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: courts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 16),
            itemBuilder: (_, index) => CourtCard(court: courts[index]),
          );
        }

        return ResponsiveCenter(
          maxWidth: 1160,
          child: GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 18,
              mainAxisSpacing: 18,
              mainAxisExtent: 326,
            ),
            itemCount: courts.length,
            itemBuilder: (_, index) => CourtCard(court: courts[index]),
          ),
        );
      },
    );
  }

  Widget _scrollable(Widget child) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [SizedBox(height: constraints.maxHeight, child: child)],
    ),
  );
}

final _accents = <RegExp, String>{
  RegExp('[àáảãạăằắẳẵặâầấẩẫậ]'): 'a',
  RegExp('[èéẻẽẹêềếểễệ]'): 'e',
  RegExp('[ìíỉĩị]'): 'i',
  RegExp('[òóỏõọôồốổỗộơờớởỡợ]'): 'o',
  RegExp('[ùúủũụưừứửữự]'): 'u',
  RegExp('[ỳýỷỹỵ]'): 'y',
  RegExp('đ'): 'd',
};

String _normalized(String text) {
  var result = text.trim().toLowerCase();
  for (final entry in _accents.entries) {
    result = result.replaceAll(entry.key, entry.value);
  }
  return result;
}

class _ChonCheDo extends StatelessWidget {
  const _ChonCheDo({required this.provider});

  final CourtProvider provider;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Mặc định'),
          selected: !provider.dangSapXepGanToi,
          onSelected: provider.isLoading ? null : (_) => provider.fetchCourts(),
        ),
        ChoiceChip(
          avatar: const Icon(Icons.near_me_rounded, size: 16),
          label: const Text('Gần tôi'),
          selected: provider.dangSapXepGanToi,
          onSelected:
              provider.isLoading ? null : (_) => provider.fetchCourtsGanToi(),
        ),
      ],
    );
  }
}
