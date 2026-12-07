import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/di/app_providers.dart';
import 'routes/app_routes.dart';
import 'theme/app_theme.dart';

/// Widget gốc của app.
///
/// Bổ sung `_AppScrollBehavior` để trên Chrome Web người dùng có thể kéo ngang
/// danh sách sân, ảnh và bảng chọn khung giờ mượt mà bằng cả chuột lẫn cảm ứng.
class DatSanApp extends StatelessWidget {
  const DatSanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: AppProviders.all,
      child: MaterialApp(
        title: 'Đặt Sân Pickleball',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const _AppScrollBehavior(),
        theme: AppTheme.light,
        initialRoute: AppRoutes.splash,
        routes: AppRoutes.routes,
      ),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}
