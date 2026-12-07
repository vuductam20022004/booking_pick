import 'package:app_dat_san_master/features/court/data/court_repository.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_detail_screen.dart';
import 'package:app_dat_san_master/features/court/presentation/screens/court_directory_map_screen.dart';
import 'package:app_dat_san_master/features/review/data/models/review.dart';
import 'package:app_dat_san_master/features/review/data/review_repository.dart';
import 'package:app_dat_san_master/features/review/presentation/providers/review_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Catalogue extends CourtRepository {
  @override
  Future<List<dynamic>> fetchCourts() async => [
    for (final (id, name, sport) in [
      (1, 'Sân A1', null),
      (2, 'Sân A2', 'pickleball'),
      (3, 'Sân tennis', 'tennis'),
      (4, 'Sân chưa có điểm', 'pickleball'),
    ])
      {
        'id': id,
        'nameSan': name,
        'sport': sport,
        'diaChi': 'Hà Nội',
        'images': '',
        'latitude': id < 4 ? 21.03 : null,
        'longitude': id < 3 ? 105.79 : 105.80,
      },
  ];
}

class _Reviews extends ReviewRepository {
  @override
  Future<List<Review>> fetchReviewsByCourtId(int courtId) async => [];
}

class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

void main() {
  testWidgets(
    'directory filters sports and opens a court sharing a map point',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ReviewProvider(repository: _Reviews()),
          child: MaterialApp(
            home: CourtDirectoryMapScreen(
              repository: _Catalogue(),
              tileProvider: _Tiles(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final sport = find.byTooltip('Lọc môn thể thao');
      final byCourt = find.byTooltip('Lọc theo sân');
      expect(find.text('Pickleball'), findsOneWidget);
      expect(
        tester.getCenter(sport).dx,
        greaterThan(tester.getCenter(byCourt).dx),
      );
      expect(find.text('2 sân có vị trí'), findsOneWidget);
      expect(find.byTooltip('Sân tennis'), findsNothing);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        hasLength(1),
      );

      await tester.tap(sport);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tất cả môn'));
      await tester.pumpAndSettle();
      expect(find.text('3 sân có vị trí'), findsOneWidget);
      expect(
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers,
        hasLength(2),
      );
      await tester.tap(sport);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pickleball'));
      await tester.pumpAndSettle();

      await tester.tap(byCourt);
      await tester.pumpAndSettle();
      expect(find.text('Sân tennis'), findsNothing);
      await tester.tap(find.text('Sân A2'));
      await tester.pumpAndSettle();
      expect(find.text('1 sân có vị trí'), findsOneWidget);
      expect(find.byTooltip('Sân A2'), findsOneWidget);
      expect(find.byTooltip('2 sân cùng khu vực'), findsNothing);
      await tester.tap(byCourt);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tất cả sân'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('2 sân cùng khu vực'));
      await tester.pumpAndSettle();
      expect(find.text('Sân A1'), findsOneWidget);
      expect(find.text('Sân A2'), findsOneWidget);
      await tester.tap(find.text('Sân A2'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CourtDetailScreen>(find.byType(CourtDetailScreen))
            .court['id'],
        2,
      );
    },
  );
}
