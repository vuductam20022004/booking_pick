import 'package:flutter/material.dart';

import '../../../../core/errors/api_exception.dart';
import '../../../../core/services/location_service.dart';
import '../../data/court_repository.dart';

/// Cách danh sách sân đang được sắp xếp.
enum CheDoSapXep {
  /// Thứ tự mặc định của server (theo id).
  macDinh,

  /// Gần người dùng nhất lên trước.
  ganToi,
}

/// State danh sách sân. Đổi tên từ `CourtProvider`.
class CourtProvider with ChangeNotifier {
  CourtProvider({CourtRepository? repository, LocationService? locationService})
      : _repository = repository ?? CourtRepository(),
        _locationService = locationService ?? LocationService.instance;

  final CourtRepository _repository;
  final LocationService _locationService;

  List<dynamic> _featuredCourts = [];
  bool _isLoading = true;
  String? _errorMessage;

  CheDoSapXep _cheDo = CheDoSapXep.macDinh;

  /// Lý do không lấy được vị trí, để UI hiện một dòng nhắc.
  ///
  /// Tách khỏi [errorMessage]: không lấy được vị trí thì danh sách VẪN hiện
  /// (theo thứ tự mặc định), nên đây là lời nhắc chứ không phải lỗi tải dữ liệu.
  /// Gộp hai thứ này lại là màn hình sẽ báo lỗi dù dữ liệu vẫn có.
  LocationResult? _ketQuaViTri;

  List<dynamic> get featuredCourts => _featuredCourts;

  bool get isLoading => _isLoading;

  /// Thông điệp lỗi để UI hiện ra, thay vì chỉ `print` như code cũ
  /// (người dùng chỉ thấy danh sách rỗng mà không biết tại sao).
  String? get errorMessage => _errorMessage;

  bool get hasError => _errorMessage != null;

  CheDoSapXep get cheDo => _cheDo;

  bool get dangSapXepGanToi => _cheDo == CheDoSapXep.ganToi;

  /// Có vị trí và đang hiển thị theo khoảng cách.
  bool get coKhoangCach => _cheDo == CheDoSapXep.ganToi && (_ketQuaViTri?.ok ?? false);

  /// Lời nhắc về vị trí, null nếu không có gì cần nhắc.
  String? get nhacViTri {
    final kq = _ketQuaViTri;
    if (_cheDo != CheDoSapXep.ganToi || kq == null || kq.ok) return null;
    return kq.thongDiep;
  }

  LocationFailure? get loiViTri =>
      _cheDo == CheDoSapXep.ganToi ? _ketQuaViTri?.failure : null;

  /// Danh sách mặc định (không dùng vị trí).
  Future<void> fetchCourts() async {
    _cheDo = CheDoSapXep.macDinh;
    _ketQuaViTri = null;
    await _tai(() => _repository.fetchCourts());
  }

  /// Bật chế độ "gần tôi": xin vị trí rồi lấy danh sách theo khoảng cách.
  ///
  /// Không lấy được vị trí thì KHÔNG để màn hình trắng — vẫn tải danh sách
  /// mặc định và đặt [nhacViTri] để UI giải thích. Người dùng từ chối quyền
  /// không phải là lý do để mất luôn danh sách sân.
  Future<void> fetchCourtsGanToi({double? banKinhKm, bool dungCache = true}) async {
    _cheDo = CheDoSapXep.ganToi;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final viTri = await _locationService.layViTri(dungCache: dungCache);
    _ketQuaViTri = viTri;

    if (!viTri.ok) {
      await _tai(() => _repository.fetchCourts());
      return;
    }

    await _tai(() => _repository.fetchCourtsNearby(
          lat: viTri.latitude!,
          lng: viTri.longitude!,
          banKinhKm: banKinhKm,
        ));
  }

  /// Tải lại theo đúng chế độ đang bật — dùng cho kéo-xuống-để-tải-lại.
  Future<void> lamMoi() {
    if (_cheDo == CheDoSapXep.ganToi) {
      // Người dùng chủ động làm mới thì bỏ cache vị trí: họ có thể vừa bật
      // quyền, vừa bật GPS, hoặc vừa di chuyển.
      return fetchCourtsGanToi(dungCache: false);
    }
    return fetchCourts();
  }

  Future<void> moCaiDatViTri() {
    if (_ketQuaViTri?.failure == LocationFailure.serviceDisabled) {
      return _locationService.moCaiDatViTri();
    }
    return _locationService.moCaiDatApp();
  }

  Future<void> _tai(Future<List<dynamic>> Function() nguon) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _featuredCourts = await nguon();
    } on ApiException catch (e) {
      _errorMessage = e.message;
      debugPrint('[CourtProvider] $e');
    } catch (e) {
      _errorMessage = 'Không tải được danh sách sân.';
      debugPrint('[CourtProvider] Loi khong mong doi: $e');
    }

    _isLoading = false;
    notifyListeners();
  }
}
