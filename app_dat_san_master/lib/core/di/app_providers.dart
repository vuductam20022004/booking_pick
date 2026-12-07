import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../features/assistant/presentation/providers/assistant_provider.dart';
import '../../features/auth/presentation/providers/register_provider.dart';
import '../../features/booking/presentation/providers/booked_slot_provider.dart';
import '../../features/booking/presentation/providers/booking_history_provider.dart';
import '../../features/booking/presentation/providers/booking_provider.dart';
import '../../features/court/presentation/providers/court_provider.dart';
import '../../features/court/presentation/providers/price_provider.dart';
import '../../features/profile/presentation/providers/user_provider.dart';
import '../../features/review/presentation/providers/review_provider.dart';

/// Nơi khai báo toàn bộ provider của app.
///
/// Trước refactor danh sách này nằm thẳng trong `main()`. Tách ra đây để thêm
/// feature mới chỉ cần sửa một file, và `main()` không phình ra nữa.
class AppProviders {
  const AppProviders._();

  static List<SingleChildWidget> get all => [
        ChangeNotifierProvider(create: (_) => CourtProvider()),
        ChangeNotifierProvider(create: (_) => PriceProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => BookingProvider()),
        ChangeNotifierProvider(create: (_) => BookedSlotProvider()),
        ChangeNotifierProvider(create: (_) => BookingHistoryProvider()),
        ChangeNotifierProvider(create: (_) => RegisterProvider()),
        ChangeNotifierProvider(create: (_) => ReviewProvider()),
        // Giu o cap app, khong o trong khung chat: dong panel roi mo lai
        // van thay doan dang noi do.
        ChangeNotifierProvider(create: (_) => AssistantProvider()),
      ];
}
