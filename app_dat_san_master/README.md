# App đặt sân pickleball

App Flutter cho hệ thống đặt sân. Nói chuyện với hai service:

| Service | Mặc định | Việc |
|---|---|---|
| Backend Java (Spring Boot) | `10.0.2.2:8080` | sân, đặt sân, thanh toán, tài khoản |
| AI service (Python) | `10.0.2.2:8000` | trợ lý hỏi đáp / tư vấn / đề nghị đặt sân |

`10.0.2.2` là localhost của máy host nhìn từ Android emulator. Máy thật trong
cùng wifi thì trỏ bằng `--dart-define`:

```bash
flutter run --dart-define=API_HOST=192.168.1.10 --dart-define=AI_HOST=192.168.1.10
```

Toàn bộ biến cấu hình nằm trong [lib/core/config/app_config.dart](lib/core/config/app_config.dart).

## Chạy

```bash
flutter pub get
flutter run
flutter test        # 24 bài
flutter analyze
```

Nếu máy ảo chỉ có 2GB RAM, bản debug có thể chết với lỗi
`Could not prepare isolate` — Dart JIT quá nặng so với RAM còn lại của guest.
Khi đó build bản release (AOT, nhẹ hơn hẳn) rồi cài bằng adb:

```bash
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## Cấu trúc

Feature-first: mỗi tính năng tự chứa `data/` và `presentation/`, phần dùng
chung nằm ở `core/` và `shared/`.

```
lib/
  app/           # MaterialApp, route, theme
  core/
    config/      # AppConfig — mọi URL và timeout
    network/     # ApiClient dùng chung: token, UTF-8, timeout, envelope lỗi
    errors/      # ApiException: message cho người dùng, debugDetail cho log
    storage/     # TokenStorage — nơi duy nhất đọc/ghi JWT
    di/          # danh sách provider
  features/
    assistant/   # trợ lý AI: nút góc phải, khung chat, thẻ xác nhận đặt sân
    auth/ booking/ court/ home/ profile/ review/ ...
  shared/widgets/
```

## Trợ lý AI

Nút tròn góc dưới bên phải, có mặt ở mọi tab. Mở ra là khung chat kéo được.

**Trợ lý không có quyền đặt sân.** Nó chỉ trả về *đề nghị* kèm giá đã hỏi từ
server; đơn chỉ được tạo khi người dùng bấm "Xác nhận đặt" trên thẻ, và khi
đó app gọi `POST /api/bookings` qua `BookingRepository` như mọi luồng khác,
kèm khoá chống trùng. Nhờ vậy hệ thống chỉ có một đường tạo đơn, và không
câu chat nào tự đặt được sân.

Cần AI service chạy sẵn — xem `D:\demo\ai-service\README.md`. Nếu nó không
chạy, trợ lý báo không kết nối được; phần còn lại của app không ảnh hưởng.
