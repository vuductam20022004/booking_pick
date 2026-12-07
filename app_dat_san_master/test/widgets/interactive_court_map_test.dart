import 'dart:async';

import 'package:app_dat_san_master/core/network/api_client.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/court_location_panel.dart';
import 'package:app_dat_san_master/features/court/presentation/widgets/interactive_court_map.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

void main() {
  const viewport = CourtMapViewport(
    latitude: 10.75654,
    longitude: 106.67802,
    approximate: true,
  );

  testWidgets('switches map layers without resetting pan or zoom', (
    tester,
  ) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: page,
            child: Column(
              children: [
                InteractiveCourtMap(
                  clubId: 1,
                  viewport: viewport,
                  tileProvider: _MemoryTiles(),
                  onShowPreview: () {},
                ),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final controller =
        tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;
    final initial = controller.camera.center;
    String? tileUrl() =>
        tester.widget<TileLayer>(find.byType(TileLayer)).urlTemplate;
    final mapCenter = tester.getCenter(find.byType(FlutterMap));
    expect(controller.camera.zoom, 13);
    expect(tileUrl(), endsWith('?layer=satellite'));
    expect(find.text('Khu vực tham khảo'), findsOneWidget);
    expect(find.byType(MarkerLayer), findsNothing);

    await tester.tap(find.byTooltip('Phóng to'));
    await tester.pump();
    expect(controller.camera.zoom, 14);

    await tester.dragFrom(mapCenter, const Offset(0, -95));
    await tester.pumpAndSettle();
    expect(controller.camera.center, isNot(initial));
    expect(page.offset, 0);

    final panned = controller.camera.center;
    final tile = TileImage(
      vsync: const TestVSync(),
      coordinates: const TileCoordinates(1, 1, 14),
      imageProvider: MemoryImage(TileProvider.transparentImage),
      onLoadComplete: (_) {},
      onLoadError: (_, __, ___) {},
      tileDisplay: const TileDisplay.instantaneous(),
      errorImage: null,
      cancelLoading: Completer<void>(),
    );
    addTearDown(tile.dispose);
    final satellite = tester.widget<TileLayer>(find.byType(TileLayer));
    final error = StateError('Tile load failed');
    satellite.errorTileCallback!(tile, error, null);
    await tester.pumpAndSettle();
    expect(find.text('Một số ô bản đồ chưa tải được.'), findsOneWidget);
    await tester.tap(find.text('Đường phố'));
    await tester.pumpAndSettle();
    expect(tileUrl(), endsWith('?layer=street'));
    expect(controller.camera.center, panned);
    expect(controller.camera.zoom, 14);

    satellite.errorTileCallback!(tile, error, null);
    await tester.pumpAndSettle();
    expect(find.text('Một số ô bản đồ chưa tải được.'), findsNothing);
    tester.widget<TileLayer>(find.byType(TileLayer)).errorTileCallback!(
      tile,
      error,
      null,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(tileUrl(), endsWith('?layer=street'));
    expect(find.text('Một số ô bản đồ chưa tải được.'), findsNothing);

    await tester.dragFrom(mapCenter, const Offset(95, 0));
    await tester.pumpAndSettle();
    expect(controller.camera.center, isNot(panned));

    await tester.tap(find.byTooltip('Thu nhỏ'));
    await tester.pump();
    expect(controller.camera.zoom, 13);

    await tester.tap(find.byTooltip('Về khu vực sân'));
    await tester.pumpAndSettle();
    expect(controller.camera.center, initial);

    final first = await tester.startGesture(mapCenter - const Offset(60, 0));
    final second = await tester.startGesture(mapCenter + const Offset(60, 0));
    await first.moveBy(const Offset(-50, 0));
    await second.moveBy(const Offset(50, 0));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();
    final streetZoom = controller.camera.zoom;
    expect(streetZoom, greaterThan(13));

    await tester.tap(find.text('Vệ tinh'));
    await tester.pumpAndSettle();
    expect(tileUrl(), endsWith('?layer=satellite'));
    expect(controller.camera.zoom, streetZoom);
  });

  testWidgets('keeps the address and directions when coordinates are missing', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final client = ApiClient(
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/sans/15/map');
        return http.Response('', 204);
      }),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CourtLocationPanel(
            clubId: 15,
            name: 'Sân A',
            address: 'Quận 5',
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sân chưa có dữ liệu bản đồ.'), findsOneWidget);
    expect(find.text('Quận 5'), findsOneWidget);
    expect(find.text('Mở Google Maps'), findsOneWidget);
  });
}
