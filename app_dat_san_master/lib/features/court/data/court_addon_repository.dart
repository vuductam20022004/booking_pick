import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

class CourtAddon {
  const CourtAddon({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.unitPrice,
  });

  final int id;
  final String name;
  final String category;
  final String unit;
  final int unitPrice;

  factory CourtAddon.fromJson(Map<String, dynamic> json) => CourtAddon(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String,
    category: json['category'] as String,
    unit: json['unit'] as String,
    unitPrice: (json['unitPrice'] as num).toInt(),
  );

  String get categoryLabel => switch (category) {
    'DRINK' => 'Đồ uống',
    'FOOD' => 'Đồ ăn',
    'EQUIPMENT' => 'Dụng cụ',
    'AMENITY' => 'Tiện ích',
    'COMBO' => 'Combo',
    _ => 'Dịch vụ',
  };
}

class CourtAddonRepository {
  CourtAddonRepository({ApiClient? apiClient})
    : _api = apiClient ?? ApiClient.instance;

  final ApiClient _api;

  Future<List<CourtAddon>> menu(int clubId) async {
    final data = await _api.get(ApiEndpoints.courtServices(clubId)) as List;
    return data.cast<Map<String, dynamic>>().map(CourtAddon.fromJson).toList();
  }
}
