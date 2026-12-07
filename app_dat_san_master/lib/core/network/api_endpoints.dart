/// Toàn bộ đường dẫn API của backend, khai báo một chỗ duy nhất.
///
/// Trước refactor mỗi service tự ghép chuỗi URL, nên khi backend đổi path thì
/// phải đi sửa từng file và rất dễ bỏ sót (đúng như lỗi POST /api/reviews/create
/// ghi chú bên dưới).
class ApiEndpoints {
  const ApiEndpoints._();

  // ---------- Auth ----------
  static const String login = '/api/auth/login';
  static const String register = '/api/user/register';
  static const String logout = '/api/user/logout';

  // ---------- Người dùng ----------
  static const String profile = '/api/users/profile';

  static String fcmToken(int userId) => '/api/users/$userId/fcm-token';

  // ---------- Sân ----------
  static const String courts = '/api/sans';
  static const String courtDirectoryTiles = '$courts/map/tiles/{z}/{x}/{y}';

  static String courtServices(int clubId) => '$courts/$clubId/services';
  static String courtMap(int clubId) => '$courts/$clubId/map.png';
  static String courtMapViewport(int clubId) => '$courts/$clubId/map';
  static String courtMapTiles(int clubId, {required String layer}) =>
      '${courtMapViewport(clubId)}/tiles/{z}/{x}/{y}?layer=$layer';

  /// Danh sách sân kèm `khoangCachKm`, sắp xếp gần trước.
  ///
  /// `lat`, `lng`, `banKinhKm` ở backend đều TUỲ CHỌN: gọi [courts] không tham
  /// số thì response y như cũ. Nhưng thiếu MỘT trong `lat`/`lng` thì backend
  /// trả 400 chứ không âm thầm bỏ qua, nên hàm này bắt buộc cả cặp.
  static String courtsNearby({
    required double lat,
    required double lng,
    double? banKinhKm,
  }) {
    final banKinh = banKinhKm == null ? '' : '&banKinhKm=$banKinhKm';
    return '$courts?lat=$lat&lng=$lng$banKinh';
  }

  static String courtPrices(int courtId) => '/api/fields/$courtId/prices';

  // ---------- Đặt sân ----------
  static const String bookings = '/api/bookings';

  static String bookedServices(int bookingId) =>
      '$bookings/$bookingId/services';

  /// Hoi gia truoc khi dat — nguon su that duy nhat ve gia.
  static const String bookingQuote = '/api/bookings/quote';
  static const String recurringBookings = '/api/bookings/recurring';
  static const String recurringBookingQuote = '$recurringBookings/quote';
  static const String bookedFields = '/api/bookings/booked-fields';

  /// Lịch sử đặt sân của CHÍNH người đang đăng nhập — backend lấy userId
  /// từ JWT. ĐÃ SỬA: trước đây path có ghép userId, nên chỉ cần đổi số trong
  /// URL là xem được lịch sử của người khác.
  static const String bookingHistory = '/api/bookings/booked-user';

  // ---------- Đánh giá ----------
  /// ĐÃ SỬA: code cũ POST vào '/api/reviews/create' trong khi backend chỉ có
  /// `@PostMapping` ở gốc '/api/reviews' -> gửi đánh giá luôn thất bại.
  static const String reviews = '/api/reviews';

  static String reviewsByCourt(int courtId) => '/api/reviews/$courtId';

  // ---------- Thanh toán MoMo ----------
  static const String createMomoPayment = '/api/payment/create-momo';
  static const String checkPaymentStatus = '/api/payment/check-status';
  static String bookingPayment(int id) => '/api/payment/bookings/$id';

  /// Backend nhận IPN từ MoMo (server-to-server). App KHÔNG gọi endpoint này,
  /// khai báo ở đây chỉ để biết đường dẫn khi cấu hình `momo.ipn-url`.
  static const String momoIpn = '/api/payment/momo-ipn';

  // ---------- Thông báo ----------
  static const String notifications = '/api/notifications';
  static String notificationRead(int id) => '$notifications/$id/read';
  static const String notificationsReadAll = '$notifications/read-all';

  // ---------- Real-time SSE ----------
  static String realtimeClubSchedule(int clubId) =>
      '/api/realtime/clubs/$clubId/schedule';
  static String realtimeClubHolds(int clubId) =>
      '/api/realtime/clubs/$clubId/holds';
  static String realtimeClubHoldsSelect(int clubId) =>
      '/api/realtime/clubs/$clubId/holds/select';
  static String realtimeClubHoldsLock(int clubId) =>
      '/api/realtime/clubs/$clubId/holds/lock';
  static String realtimeClubHoldsRelease(int clubId) =>
      '/api/realtime/clubs/$clubId/holds/release';
  static const String realtimeDirectChat = '/api/realtime/direct';
  static String realtimeGroupChat(int groupId) =>
      '/api/realtime/groups/$groupId';
}
