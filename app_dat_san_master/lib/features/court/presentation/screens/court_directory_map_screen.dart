import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/errors/api_exception.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../../../shared/widgets/app_state_view.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import '../../data/court_repository.dart';
import '../widgets/diem_sao_chip.dart';
import 'court_detail_screen.dart';

enum _MapSport {
  all('Tất cả môn'),
  pickleball('Pickleball');

  const _MapSport(this.label);
  final String label;
}

class CourtDirectoryMapScreen extends StatefulWidget {
  const CourtDirectoryMapScreen({
    super.key,
    required this.repository,
    this.tileProvider,
  });

  final CourtRepository repository;
  final TileProvider? tileProvider;

  @override
  State<CourtDirectoryMapScreen> createState() =>
      _CourtDirectoryMapScreenState();
}

class _CourtDirectoryMapScreenState extends State<CourtDirectoryMapScreen> {
  static const _minZoom = 5.0;
  static const _maxZoom = 19.0;
  late Future<List<dynamic>> _courts = widget.repository.fetchCourts();
  _MapSport _sport = _MapSport.pickleball;
  int _courtId = 0;
  bool _tileFailed = false;
  int _tileAttempt = 0;

  void _selectFilters(_MapSport sport, int courtId) {
    if (_sport == sport && _courtId == courtId) return;
    setState(() {
      _sport = sport;
      _courtId = courtId;
      _tileFailed = false;
      _tileAttempt++;
    });
  }

  void _tileError(int attempt) {
    if (!mounted || _tileFailed || attempt != _tileAttempt) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tileFailed && attempt == _tileAttempt) {
        setState(() => _tileFailed = true);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _openCourts(List<_CourtPin> courts) async {
    final choice = await showModalBottomSheet<_CourtPin>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 600),
      builder: (sheet) => FractionallySizedBox(
        heightFactor: courts.length == 1 ? .38 : .68,
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  courts.length == 1
                      ? 'Sân đã chọn'
                      : '${courts.length} sân tại khu vực này',
                  style: Theme.of(sheet).textTheme.titleMedium,
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: courts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, index) {
                    final pin = courts[index];
                    return SurfaceCard(
                      padding: const EdgeInsets.all(10),
                      onTap: () => Navigator.pop(sheet, pin),
                      child: Row(
                        children: [
                          AppNetworkImage(
                            url: pin.court['images']?.toString(),
                            width: 64,
                            height: 64,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pin.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  pin.court['diaChi']?.toString() ??
                                      'Sân chưa cập nhật địa chỉ',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          DiemSaoChip(court: pin.court, hienSoLuot: false),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textMuted,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => CourtDetailScreen(court: choice.court)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = AppBreakpoints.isDesktop(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Bản đồ sân')),
      body: FutureBuilder<List<dynamic>>(
        future: _courts,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return AppErrorView(
              message: error is ApiException
                  ? error.message
                  : 'Không tải được danh sách sân.',
              onRetry: () =>
                  setState(() => _courts = widget.repository.fetchCourts()),
            );
          }
          final available = snapshot.data!
              .whereType<Map<String, dynamic>>()
              .map(_CourtPin.fromCatalogue)
              .whereType<_CourtPin>()
              .where(
                (pin) => _sport == _MapSport.all || pin.sport == _sport.name,
              )
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
          final selected =
              available.where((pin) => pin.id == _courtId).firstOrNull;
          final pins = selected == null ? available : [selected];
          final locations = <LatLng, List<_CourtPin>>{};
          for (final pin in pins) {
            locations.putIfAbsent(pin.point, () => []).add(pin);
          }
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1140),
                child: Padding(
                  padding: EdgeInsets.all(isDesktop ? 18 : 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: isDesktop
                              ? const BorderRadius.vertical(
                                  top: Radius.circular(18),
                                )
                              : null,
                          border: Border(
                            top: isDesktop
                                ? const BorderSide(color: AppColors.border)
                                : BorderSide.none,
                            left: isDesktop
                                ? const BorderSide(color: AppColors.border)
                                : BorderSide.none,
                            right: isDesktop
                                ? const BorderSide(color: AppColors.border)
                                : BorderSide.none,
                            bottom: const BorderSide(color: AppColors.border),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${pins.length} sân có vị trí',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Danh sách sân trên bản đồ',
                              onPressed:
                                  pins.isEmpty ? null : () => _openCourts(pins),
                              icon: const Icon(Icons.format_list_bulleted_rounded),
                            ),
                          ],
                        ),
                      ),
                      if (_tileFailed)
                        Container(
                          color: AppColors.warningSoft,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text('Một số ô bản đồ chưa tải được.'),
                              ),
                              TextButton(
                                onPressed: () => setState(() {
                                  _tileFailed = false;
                                  _tileAttempt++;
                                }),
                                child: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: isDesktop
                              ? const BorderRadius.vertical(
                                  bottom: Radius.circular(18),
                                )
                              : BorderRadius.zero,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (locations.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(top: 64),
                                  child: AppEmptyView(
                                    icon: Icons.location_off_outlined,
                                    message:
                                        'Chưa có sân có vị trí cho bộ lọc này.',
                                  ),
                                )
                              else
                                _map(locations),
                              Positioned(
                                top: 12,
                                left: 12,
                                right: 12,
                                child: Align(
                                  alignment: Alignment.topRight,
                                  child: Wrap(
                                    alignment: WrapAlignment.end,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [
                                      _MapFilterButton<int>(
                                        label: 'Sân',
                                        valueLabel:
                                            selected?.name ?? 'Tất cả sân',
                                        tooltip: 'Lọc theo sân',
                                        value: _courtId,
                                        options: {
                                          0: 'Tất cả sân',
                                          for (final pin in available)
                                            pin.id: pin.name,
                                        },
                                        onSelected: (id) =>
                                            _selectFilters(_sport, id),
                                      ),
                                      _MapFilterButton<_MapSport>(
                                        label: 'Môn thể thao',
                                        valueLabel: _sport.label,
                                        tooltip: 'Lọc môn thể thao',
                                        value: _sport,
                                        options: {
                                          for (final sport in _MapSport.values)
                                            sport: sport.label,
                                        },
                                        onSelected: (sport) =>
                                            _selectFilters(sport, 0),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          'Vị trí sân tham khảo · © VIETMAP',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _map(Map<LatLng, List<_CourtPin>> locations) {
    final attempt = _tileAttempt;
    return FlutterMap(
      key: ValueKey((_sport, _courtId)),
      options: MapOptions(
        initialCenter: locations.keys.first,
        initialZoom: 13,
        initialCameraFit: locations.length < 2
            ? null
            : CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(locations.keys.toList()),
                padding: const EdgeInsets.fromLTRB(44, 78, 44, 44),
                maxZoom: 13,
              ),
        minZoom: _minZoom,
        maxZoom: _maxZoom,
        cameraConstraint: CameraConstraint.containCenter(
          bounds: LatLngBounds(const LatLng(7, 100), const LatLng(24.5, 116)),
        ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          key: ValueKey(attempt),
          urlTemplate:
              '${AppConfig.apiBaseUrl}${ApiEndpoints.courtDirectoryTiles}',
          minNativeZoom: _minZoom.toInt(),
          maxNativeZoom: _maxZoom.toInt(),
          panBuffer: 0,
          tileProvider: widget.tileProvider,
          userAgentPackageName: 'com.example.app_dat_san_master',
          errorTileCallback: (_, __, ___) => _tileError(attempt),
        ),
        MarkerLayer(
          markers: [
            for (final entry in locations.entries)
              Marker(
                point: entry.key,
                width: 48,
                height: 48,
                child: IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white, width: 2),
                  ),
                  tooltip: entry.value.length == 1
                      ? entry.value.single.name
                      : '${entry.value.length} sân cùng khu vực',
                  onPressed: () => _openCourts(entry.value),
                  icon: entry.value.length == 1
                      ? const Icon(Icons.sports_tennis_rounded, size: 20)
                      : Text(
                          '${entry.value.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _MapFilterButton<T> extends StatelessWidget {
  const _MapFilterButton({
    required this.label,
    required this.valueLabel,
    required this.tooltip,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final String valueLabel;
  final String tooltip;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 142,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<T>(
            tooltip: tooltip,
            initialValue: value,
            position: PopupMenuPosition.under,
            onSelected: onSelected,
            itemBuilder: (_) => [
              for (final option in options.entries)
                CheckedPopupMenuItem<T>(
                  value: option.key,
                  checked: option.key == value,
                  child: Text(
                    option.value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          valueLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CourtPin {
  const _CourtPin(this.court, this.point, this.name, this.sport);

  final Map<String, dynamic> court;
  final LatLng point;
  final String name;
  final String sport;
  int get id => court['id'] as int;

  static _CourtPin? fromCatalogue(Map<String, dynamic> court) {
    final lat = court['latitude'];
    final lng = court['longitude'];
    final id = court['id'];
    final name = court['nameSan']?.toString().trim() ?? '';
    if (id is! int ||
        id <= 0 ||
        name.isEmpty ||
        lat is! num ||
        lng is! num ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 85.05112878 ||
        lng.abs() > 180 ||
        (lat == 0 && lng == 0)) {
      return null;
    }
    final sport = court['sport']?.toString().trim().toLowerCase() ?? '';
    return _CourtPin(
      court,
      LatLng(lat.toDouble(), lng.toDouble()),
      name,
      sport.isEmpty ? 'pickleball' : sport,
    );
  }
}
