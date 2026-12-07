import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../shared/widgets/responsive_layout.dart';
import 'interactive_court_map.dart';

class CourtLocationPanel extends StatefulWidget {
  const CourtLocationPanel({
    super.key,
    required this.clubId,
    required this.name,
    required this.address,
    this.client,
  });

  final int clubId;
  final String name;
  final String address;
  final ApiClient? client;

  static Uri googleMapsUrl(String name, String address) =>
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': [
          name.trim(),
          address.trim(),
        ].where((part) => part.isNotEmpty).join(', '),
      });

  @override
  State<CourtLocationPanel> createState() => _CourtLocationPanelState();
}

class _CourtLocationPanelState extends State<CourtLocationPanel> {
  late Future<CourtMapViewport?> _viewport;
  bool _showPreview = false;

  @override
  void initState() {
    super.initState();
    _viewport = _load();
  }

  @override
  void didUpdateWidget(covariant CourtLocationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clubId != widget.clubId ||
        oldWidget.client != widget.client) {
      _viewport = _load();
      _showPreview = false;
    }
  }

  Future<CourtMapViewport?> _load() async {
    final api = widget.client ?? ApiClient.instance;
    final data = await api.get(ApiEndpoints.courtMapViewport(widget.clubId));
    return data == null
        ? null
        : CourtMapViewport.fromJson(data as Map<String, dynamic>);
  }

  void _retry() => setState(() {
    _showPreview = false;
    _viewport = _load();
  });

  Future<void> _openMaps() async {
    try {
      if (await launchUrl(
        CourtLocationPanel.googleMapsUrl(widget.name, widget.address),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } on Exception {
      // Keep the location details on screen if the device cannot open the link.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Không mở được Google Maps')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.map_outlined,
                  size: 18,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Vị trí sân', style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.address.trim().isEmpty
                      ? 'Sân chưa cập nhật địa chỉ'
                      : widget.address,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: FutureBuilder<CourtMapViewport?>(
              future: _viewport,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 240,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError || _showPreview) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StaticMapPreview(clubId: widget.clubId),
                      TextButton.icon(
                        onPressed: _retry,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Mở lại bản đồ tương tác'),
                      ),
                    ],
                  );
                }
                final viewport = snapshot.data;
                if (viewport == null) {
                  return _mapNotice(context, 'Sân chưa có dữ liệu bản đồ.');
                }
                return InteractiveCourtMap(
                  key: ValueKey((
                    widget.clubId,
                    viewport.latitude,
                    viewport.longitude,
                    viewport.approximate,
                  )),
                  clubId: widget.clubId,
                  viewport: viewport,
                  onShowPreview: () => setState(() => _showPreview = true),
                );
              },
            ),
          ),
          if (widget.name.trim().isNotEmpty ||
              widget.address.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _openMaps,
              icon: const Icon(Icons.directions_outlined, size: 18),
              label: const Text('Mở Google Maps'),
            ),
          ],
        ],
      ),
    );
  }
}

class _StaticMapPreview extends StatelessWidget {
  const _StaticMapPreview({required this.clubId});

  final int clubId;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Image.network(
      '${AppConfig.apiBaseUrl}${ApiEndpoints.courtMap(clubId)}',
      semanticLabel: 'Ảnh bản đồ khu vực sân',
      width: double.infinity,
      fit: BoxFit.contain,
      frameBuilder:
          (context, child, frame, synchronous) =>
              synchronous || frame != null
                  ? child
                  : const LinearProgressIndicator(),
      errorBuilder:
          (context, error, stack) =>
              _mapNotice(context, 'Hiện chưa tải được ảnh bản đồ.'),
    ),
  );
}

Widget _mapNotice(BuildContext context, String message) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: AppColors.surfaceMuted,
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: AppColors.border),
  ),
  child: Row(
    children: [
      const Icon(
        Icons.location_off_outlined,
        size: 18,
        color: AppColors.textSecondary,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          message,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
        ),
      ),
    ],
  ),
);
