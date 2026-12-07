import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_endpoints.dart';

enum _MapLayer { street, satellite }

class CourtMapViewport {
  const CourtMapViewport({
    required this.latitude,
    required this.longitude,
    required this.approximate,
  });

  factory CourtMapViewport.fromJson(Map<String, dynamic> json) =>
      CourtMapViewport(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        approximate: json['approximate'] as bool,
      );

  final double latitude;
  final double longitude;
  final bool approximate;
}

class InteractiveCourtMap extends StatefulWidget {
  const InteractiveCourtMap({
    super.key,
    required this.clubId,
    required this.viewport,
    required this.onShowPreview,
    this.tileProvider,
  });

  final int clubId;
  final CourtMapViewport viewport;
  final VoidCallback onShowPreview;
  final TileProvider? tileProvider;

  @override
  State<InteractiveCourtMap> createState() => _InteractiveCourtMapState();
}

class _InteractiveCourtMapState extends State<InteractiveCourtMap> {
  static const _minZoom = 11.0;
  static const _maxZoom = 19.0;
  static const _panRadius = 0.12;
  final _controller = MapController();
  late final _center = LatLng(
    widget.viewport.latitude,
    widget.viewport.longitude,
  );
  late final _initialZoom = widget.viewport.approximate ? 13.0 : 16.0;

  bool _ready = false;
  bool _canZoomIn = true;
  bool _canZoomOut = true;
  bool _tileFailed = false;
  int _tileAttempt = 0;
  _MapLayer _layer = _MapLayer.satellite;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _zoom(double step) {
    final current = _controller.camera;
    _controller.move(
      current.center,
      (current.zoom + step).clamp(_minZoom, _maxZoom),
    );
  }

  void _positionChanged(MapCamera camera, bool _) {
    final canZoomIn = camera.zoom < _maxZoom;
    final canZoomOut = camera.zoom > _minZoom;
    if (!mounted || (_canZoomIn == canZoomIn && _canZoomOut == canZoomOut)) {
      return;
    }
    setState(() {
      _canZoomIn = canZoomIn;
      _canZoomOut = canZoomOut;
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

  void _loadLayer(_MapLayer layer) => setState(() {
    _layer = layer;
    _tileFailed = false;
    _tileAttempt++;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final attempt = _tileAttempt;
    final bounds = LatLngBounds(
      LatLng(
        (_center.latitude - _panRadius).clamp(-85.0, 85.0),
        (_center.longitude - _panRadius).clamp(-180.0, 180.0),
      ),
      LatLng(
        (_center.latitude + _panRadius).clamp(-85.0, 85.0),
        (_center.longitude + _panRadius).clamp(-180.0, 180.0),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<_MapLayer>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: _MapLayer.street,
              icon: Icon(Icons.map_outlined, size: 17),
              label: Text('Đường phố'),
            ),
            ButtonSegment(
              value: _MapLayer.satellite,
              icon: Icon(Icons.satellite_alt_outlined, size: 17),
              label: Text('Vệ tinh'),
            ),
          ],
          selected: {_layer},
          onSelectionChanged: (selection) => _loadLayer(selection.single),
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: SizedBox(
              height: 268,
              width: double.infinity,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: _initialZoom,
                      minZoom: _minZoom,
                      maxZoom: _maxZoom,
                      cameraConstraint: CameraConstraint.containCenter(
                        bounds: bounds,
                      ),
                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      interactionOptions: const InteractionOptions(
                        flags:
                            InteractiveFlag.drag |
                            InteractiveFlag.pinchMove |
                            InteractiveFlag.pinchZoom |
                            InteractiveFlag.doubleTapZoom |
                            InteractiveFlag.scrollWheelZoom,
                      ),
                      onMapReady: () {
                        if (mounted) setState(() => _ready = true);
                      },
                      onPositionChanged: _positionChanged,
                    ),
                    children: [
                      TileLayer(
                        key: ValueKey(attempt),
                        urlTemplate:
                            '${AppConfig.apiBaseUrl}${ApiEndpoints.courtMapTiles(widget.clubId, layer: _layer.name)}',
                        minNativeZoom: _minZoom.toInt(),
                        maxNativeZoom: _maxZoom.toInt(),
                        panBuffer: 0,
                        keepBuffer: 1,
                        userAgentPackageName: 'com.example.app_dat_san_master',
                        tileProvider: widget.tileProvider,
                        errorTileCallback: (_, __, ___) => _tileError(attempt),
                      ),
                      if (!widget.viewport.approximate)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: _center,
                              width: 42,
                              height: 42,
                              alignment: Alignment.topCenter,
                              child: Semantics(
                                label: 'Vị trí sân',
                                child: const Icon(
                                  Icons.location_on,
                                  size: 40,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (widget.viewport.approximate)
                    const Positioned(
                      top: 10,
                      left: 10,
                      child: _MapLabel('Khu vực tham khảo'),
                    ),
                  const Positioned(
                    bottom: 10,
                    left: 10,
                    child: _MapLabel('© VIETMAP'),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.surface.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppColors.cardShadow,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Phóng to',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                _ready && _canZoomIn ? () => _zoom(1) : null,
                            icon: const Icon(Icons.add_rounded, size: 20),
                          ),
                          const SizedBox(width: 28, child: Divider(height: 1)),
                          IconButton(
                            tooltip: 'Thu nhỏ',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                _ready && _canZoomOut ? () => _zoom(-1) : null,
                            icon: const Icon(Icons.remove_rounded, size: 20),
                          ),
                          const SizedBox(width: 28, child: Divider(height: 1)),
                          IconButton(
                            tooltip: 'Về khu vực sân',
                            visualDensity: VisualDensity.compact,
                            onPressed:
                                _ready
                                    ? () =>
                                        _controller.move(_center, _initialZoom)
                                    : null,
                            icon: const Icon(
                              Icons.my_location_outlined,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_tileFailed) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.warningSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Một số ô bản đồ chưa tải được.',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => _loadLayer(_layer),
                      child: const Text('Thử lại'),
                    ),
                    TextButton(
                      onPressed: widget.onShowPreview,
                      child: const Text('Xem ảnh tĩnh'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MapLabel extends StatelessWidget {
  const _MapLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: AppColors.border),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    ),
  );
}
