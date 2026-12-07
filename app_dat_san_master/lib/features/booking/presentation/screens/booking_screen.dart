import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:app_dat_san_master/app/theme/app_colors.dart';
import 'package:app_dat_san_master/features/court/presentation/providers/court_provider.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_grid_card.dart';
import 'package:app_dat_san_master/shared/widgets/app_shimmer.dart';
import 'package:app_dat_san_master/shared/widgets/app_state_view.dart';
import 'package:app_dat_san_master/shared/widgets/responsive_layout.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final TextEditingController _searchController = TextEditingController();
  String searchText = '';

  @override
  void initState() {
    super.initState();
    final courtProvider = context.read<CourtProvider>();
    Future.microtask(courtProvider.fetchCourts);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<CourtProvider>(context);
    final allCourts = provider.featuredCourts;
    final courts = allCourts.whereType<Map<String, dynamic>>().where((court) {
      if (searchText.isEmpty) return true;
      final name = (court['nameSan'] ?? '').toString().toLowerCase();
      final address = (court['diaChi'] ?? '').toString().toLowerCase();
      return name.contains(searchText) || address.contains(searchText);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: Navigator.canPop(context),
        title: const Text('Chọn sân đặt lịch'),
      ),
      body: Column(
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: ResponsiveCenter(
              maxWidth: 1180,
              heightFactor: 1,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    searchText = value.toLowerCase().trim();
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Tìm sân theo tên hoặc địa chỉ...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: searchText.isNotEmpty
                      ? IconButton(
                          tooltip: 'Xoá tìm kiếm',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => searchText = '');
                          },
                          icon: const Icon(Icons.close_rounded, size: 18),
                        )
                      : null,
                ),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: provider.lamMoi,
              child: _buildGrid(provider, courts),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGrid(
    CourtProvider provider,
    List<Map<String, dynamic>> courts,
  ) {
    if (provider.isLoading) {
      return ResponsiveCenter(
        maxWidth: 1180,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cols = AppBreakpoints.compactGridColumns(constraints.maxWidth);
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 224,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => const AppShimmer(
                child: SkeletonBox(height: 224, radius: 16),
              ),
            );
          },
        ),
      );
    }

    if (provider.hasError) {
      return AppErrorView(
        message: provider.errorMessage ?? 'Không tải được danh sách sân.',
        onRetry: provider.lamMoi,
      );
    }

    if (courts.isEmpty) {
      return AppEmptyView(
        icon: Icons.sports_tennis_rounded,
        message: searchText.isNotEmpty
            ? 'Không tìm thấy sân phù hợp với từ khoá.'
            : 'Hiện chưa có sân nào để đặt lịch.',
      );
    }

    return ResponsiveCenter(
      maxWidth: 1180,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cols = AppBreakpoints.compactGridColumns(constraints.maxWidth);
          return GridView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              mainAxisExtent: 228,
            ),
            itemCount: courts.length,
            itemBuilder: (_, index) => CourtGridCard(court: courts[index]),
          );
        },
      ),
    );
  }
}
