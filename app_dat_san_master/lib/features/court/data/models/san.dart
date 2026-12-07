/// Một sân bóng, map từ `GET /api/sans`.
class San {
  final int id;
  final String nameSan;
  final String diaChi;
  final String gioMoCua;
  final String chuThich;
  final String tienIch;
  /// Chuoi rating cu, fix cung trong DB. GIU de tuong thich, nhung
  /// DUNG [diemTrungBinh] cho code moi.
  final String rating;
  final String images;

  /// Diem trung binh thuc, null khi chua co danh gia nao.
  final double? diemTrungBinh;

  /// So luot danh gia, 0 khi chua ai danh gia.
  final int soLuotDanhGia;

  /// Khoang cach (km) tu vi tri nguoi dung; null khi khong goi kem lat/lng
  /// hoac khi san chua co toa do.
  final double? khoangCachKm;

  San({
    required this.id,
    required this.nameSan,
    required this.diaChi,
    required this.gioMoCua,
    required this.chuThich,
    required this.tienIch,
    required this.rating,
    required this.images,
    this.diemTrungBinh,
    this.soLuotDanhGia = 0,
    this.khoangCachKm,
  });

  /// CHÚ Ý VỀ KEY `chuThich`:
  /// Backend (entity `San`) có getter sai chính tả `getChiThich()`, nên JSON
  /// trả về key là **chiThich**, không phải `chuThich`. Code cũ đọc
  /// `json['chuThich']` -> luôn null -> gán vào field non-nullable sẽ ném
  /// TypeError và làm vỡ cả danh sách sân.
  /// Ở đây đọc cả hai cách viết để chạy được với backend cũ lẫn mới.
  ///
  /// Mọi field đều có giá trị mặc định: một bản ghi thiếu dữ liệu không được
  /// phép làm sập toàn bộ màn hình.
  factory San.fromJson(Map<String, dynamic> json) {
    return San(
      id: (json['id'] as num?)?.toInt() ?? 0,
      nameSan: _str(json['nameSan']),
      diaChi: _str(json['diaChi']),
      gioMoCua: _str(json['gioMoCua']),
      chuThich: _str(json['chiThich'] ?? json['chuThich']),
      tienIch: _str(json['tienIch']),
      rating: _str(json['rating']),
      images: _str(json['images']),
      diemTrungBinh: _num(json['diemTrungBinh']),
      soLuotDanhGia: _num(json['soLuotDanhGia'])?.toInt() ?? 0,
      khoangCachKm: _num(json['khoangCachKm']),
    );
  }

  static String _str(Object? value) => value?.toString() ?? '';

  /// Doc so an toan: backend tra null cho san chua co danh gia / chua co
  /// toa do, va key co the thieu han.
  static double? _num(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Chua co danh gia nao - UI phai hien "Chua co danh gia" chu khong hien 0.
  bool get chuaCoDanhGia => soLuotDanhGia == 0 || diemTrungBinh == null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'nameSan': nameSan,
        'diaChi': diaChi,
        'gioMoCua': gioMoCua,
        'chiThich': chuThich,
        'tienIch': tienIch,
        'rating': rating,
        'images': images,
        'diemTrungBinh': diemTrungBinh,
        'soLuotDanhGia': soLuotDanhGia,
        'khoangCachKm': khoangCachKm,
      };

  @override
  String toString() => 'San($id, $nameSan)';
}
