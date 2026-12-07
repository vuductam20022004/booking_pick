# Ngữ cảnh frontend Flutter

Đối chiếu working tree ngày 24/11/2026. App nằm ở [`app_dat_san_master/`](../../app_dat_san_master/README.md), khai báo Dart `^3.7.2` và có Git riêng. Khi xem thay đổi FE từ gốc workspace, dùng `git -C app_dat_san_master status --short` và `git -C app_dat_san_master diff`. Code chạy nằm trong `lib/`. `legacy_backup/` được giữ làm bản tham chiếu và loại khỏi analyzer.

## Điểm vào và tổ chức mã

| Đường dẫn dưới `app_dat_san_master/` | Vai trò |
|---|---|
| `lib/main.dart` | Khởi tạo Firebase, notification rồi chạy `DatSanApp` |
| `lib/app/app.dart`, `lib/app/routes/app_routes.dart`, `lib/app/theme/` | `MaterialApp`, named route cho màn hình không tham số, theme chung. Màn hình có dữ liệu đầu vào dùng `MaterialPageRoute`. |
| `lib/core/di/app_providers.dart` | Đăng ký `ChangeNotifierProvider` cấp app. Màn hình lấy state bằng Provider. |
| `lib/core/config/app_config.dart`, `lib/core/network/` | URL, timeout, route Java và HTTP dùng chung. Repository có thể nhận client qua constructor để kiểm thử. |
| `lib/features/` | Tổ chức theo tính năng, thường có `data/` cho repository/model và `presentation/` cho màn hình/provider/widget. Một số màn lịch sử, giá và danh sách sân đang đọc map JSON. |
| `lib/shared/widgets/` | Loading skeleton, màn hình lỗi/rỗng, ảnh mạng có fallback |
| `android/`, `ios/` | Cấu hình plugin và quyền native. Vị trí foreground đã được khai báo ở manifest Android và plist iOS. |

`SplashScreen` dùng `TokenStorage.hasValidToken()` để chọn đăng nhập hoặc shell. `MainShellScreen` có Home, Lịch sử, Đặt Sân, Cộng đồng và Thông tin. Nút trợ lý nằm ở shell nên dùng được từ các tab. `CommunityHubScreen` có hai mục Nhóm và Xé vé. Biểu tượng tin nhắn trên Cộng đồng và Trang chủ mở màn Bạn bè và tin nhắn.

```mermaid
flowchart LR
    SCREEN["Màn hình Flutter / ChangeNotifier"] --> REPO["Repository → ApiClient"]
    REPO -->|"Đăng nhập, sân, lịch, giá, review, MoMo"| JAVA["Java REST"]
    REPO -->|"POST /chat: message và history"| AI["AI service"]
    AI -->|"answer, sources, proposal"| SCREEN
    SCREEN -->|"Khách bấm xác nhận proposal"| BOOK["BookingRepository tạo đơn qua Java"]
    JAVA -->|"FCM"| PUSH["NotificationService của app"]
```

## Cấu hình và phiên

- [AppConfig](../../app_dat_san_master/lib/core/config/app_config.dart) dùng mặc định `http://10.0.2.2:8080` cho Java và `http://10.0.2.2:8000` cho AI trên Android emulator. `API_SCHEME` áp dụng cho cả hai service. `API_HOST`, `API_PORT`, `AI_HOST` và `AI_PORT` là `--dart-define`. Máy thật cần địa chỉ mà thiết bị truy cập được.
- [ApiClient](../../app_dat_san_master/lib/core/network/api_client.dart) đọc JWT qua `TokenStorage` trong SharedPreferences, gắn Bearer token cho cả Java và AI, decode UTF-8 và chuyển lỗi thành `ApiException`. Log response bật theo mặc định của `ENABLE_API_LOG`. Dùng `--dart-define=ENABLE_API_LOG=false` khi kiểm với dữ liệu thật.
- `AuthRepository` đăng nhập/đăng ký qua Java và xóa token khi đăng xuất. `UserProvider` đọc profile rồi đồng bộ FCM token sau đăng nhập. `NotificationService` xin quyền và nhận push. `NotificationScreen` hiện chỉ có nội dung rỗng theo tab.

## Luồng và hợp đồng cần giữ

Các đường dẫn tính từ `lib/`.

| Luồng | Đi từ đâu và đọc gì |
|---|---|
| Danh sách sân, chi tiết và giá | `features/home/` và `features/court/` → `CourtProvider` và `CourtPriceRepository` → `GET /api/sans`, `GET /api/fields/{courtId}/prices`. `courtId` ở URL giá là ID cơ sở. `DiemSaoChip` dùng điểm động và số lượt từ Java. |
| Màn bảng giá | Nút **Bảng giá** trong `CourtDetailScreen` truyền mã và tên cơ sở sang `CourtPriceScreen`. Màn tải bảng giá qua `CourtPriceRepository`, nhóm theo sân con và lọc tại chỗ. Hiện khung giờ và đơn giá mỗi ô 30 phút, theo cùng đơn vị với checkout. |
| Sân gần tôi | `AllCourtsScreen` → `CourtProvider.fetchCourtsGanToi` → `LocationService` → `GET /api/sans?lat=&lng=&banKinhKm=` với bán kính tùy chọn. Khi vị trí thất bại, app tải danh sách thường và hiện lời nhắc. `KhoangCachChip` dùng `khoangCachKm` từ Java, hiển thị mét dưới 1 km và km từ 1 km, ẩn khi thiếu số. |
| Đặt sân thủ công | `CourtDetailScreen` → `SlotPickerScreen` → `BookingInfoScreen` → `PaymentScreen`. Lưới dùng giá, lịch bận và slot 30 phút. Lượt mở mới và đổi ngày bắt đầu với lưới chưa chọn. `fieldId` gửi trong chi tiết là tên sân con. `PaymentScreen` tải menu và báo giá, rồi gửi `expectedTotalPrice` và `Idempotency-Key` khi xác nhận. Java tính lại giá khi ghi. |
| MoMo | `PaymentScreen` → `MomoPaymentDialog` → `PaymentRepository`. Order ID dạng `BOOK_<bookingId>_<timestamp>`. `resultCode=0` khi tạo giao dịch mở QR/deeplink. App poll mỗi 3 giây và coi đã trả tiền khi thấy `isPaid: true`. |
| Lịch sử và review | `BookingHistoryRepository` gọi `GET /api/bookings/booked-user`. Chạm một dòng mở `VoteQualityScreen` → `showRatingDialog` → `ReviewProvider` → `POST /api/reviews`. Sau khi lưu, provider tải lại review của sân. Chi tiết sân cũng đọc review qua provider này. |
| Đặt lại sân | `VoteQualityScreen` mở `SlotPickerScreen` với cơ sở trong lịch sử và ưu tiên `fieldId` còn trong bảng giá. Lấy giá và lịch bận mới, bắt đầu ở hôm nay theo giờ Việt Nam và đi qua bước chọn giờ, báo giá, xác nhận hiện có. [Kế hoạch](../plans/rebook-court.md) |
| Tìm giờ trống | `SlotPickerScreen` mở `SlotSuggestionsSheet`. Lọc khung liên tiếp 30–120 phút cùng sân con, dùng chung điều kiện ô trống với lưới. Lấy lại giá và lịch bận khi khách chọn gợi ý rồi mở `BookingInfoScreen`. [Kế hoạch](../plans/quick-slot-search.md) |
| Địa chỉ và bản đồ | `CourtDetailScreen` → `CourtLocationPanel` tải tâm sân. `InteractiveCourtMap` chọn Đường phố hoặc Vệ tinh và giữ camera khi đổi lớp. Cả hai dùng tile VietMap qua Java, hỗ trợ kéo, chụm, cuộn chuột, nút zoom và về tâm sân. Ảnh tĩnh có sẵn khi tile lỗi. **Mở Google Maps** dùng tên sân và địa chỉ. |
| Tìm sân trên Trang chủ | Sau ô tìm có nút GPS mở `AllCourtsScreen(nearby: true)` và nút ghim mở `CourtDirectoryMapScreen`. Hai ô góc phải lọc môn và lọc sân. Bản đồ dùng tọa độ danh mục và gom điểm trùng. Sân thiếu tọa độ vẫn hiện ở danh sách. Hàng trên cùng có cờ Việt Nam và Vương quốc Anh. [Kế hoạch](../plans/court-discovery-map.md) |
| Xé vé | `VoteQualityScreen` → `BookingGamePanel` dùng `bookingDetailId` để mở kèo. `CommunityScreen` tải kèo sắp diễn ra, giữ/trả chỗ và đóng kèo qua `CommunityApi`. |
| Bạn bè và tin nhắn | `SocialScreen` tìm người theo tên, gửi và xử lý lời mời. `DirectChatScreen` đọc tin cũ theo cursor, tải tin mới mỗi 4 giây khi mở và tái sử dụng UUID khi thử gửi lại cùng bản nháp. |
| Nhóm cộng đồng | `GroupDirectory` lấy Khám phá, Nhóm của tôi và Lời mời qua `GroupApi`. `GroupScreen` hiển thị thẻ hoặc chat theo quyền Java. `GroupChat` dùng `before` theo ID để đọc cũ và `after` theo phiên bản để nhận tin mới hoặc tin vừa ẩn. |
| Giao diện nhắn tin | `DirectChatScreen` và `GroupChat` dùng `ConversationView` và `MessageBubble`. Dữ liệu được sắp từ mới nhất, mốc ngày và giờ gửi dùng múi giờ máy. Ô soạn phản hồi theo bản nháp và trạng thái gửi. Chat nhóm có tên người gửi và menu ẩn tin theo quyền. [Kế hoạch](../plans/street-map-chat-refresh.md) |
| Điểm vào nhắn tin | Route Flutter `/chat`, biểu tượng Trang chủ và biểu tượng Cộng đồng mở `SocialScreen` với bạn bè từ Java. Thẻ bạn bè mở `DirectChatScreen`. Nút **Trợ lý đặt sân** mở `AssistantPanel` với bố cục riêng và các câu gợi ý điền vào bản nháp. |
| Trang chủ | `HomeScreen` tải lịch gần nhất, danh sách sân, kèo còn chỗ và nhóm bằng các truy vấn độc lập. Ô tìm sân chuyển từ khóa sang `AllCourtsScreen`. Thẻ lịch mở `VoteQualityScreen`, thẻ kèo tải trạng thái mới tại `CommunityGameDetailScreen`. |
| Chat trợ lý và proposal | `AssistantFab` → `AssistantPanel` → `AssistantProvider` → `AssistantRepository`. History nằm trong bộ nhớ của provider cấp app, giữ khi đóng panel. Repository gửi tối đa 8 tin trước đó cho chat chữ và voice, bỏ lượt pending. Các bước gọi LLM ở Python dùng cùng cửa sổ 8 tin và lược nội dung lịch đặt cá nhân. Bấm thẻ xác nhận gọi `BookingRepository.createBooking` với khóa retry theo proposal. Luồng trợ lý tạo đơn với `paymentMethod: LATER`. |

## Trạng thái tích hợp khi khảo sát

- **Đặt sân định kỳ.** Từ `SlotPickerScreen`, chọn các ô liền nhau trên một sân con rồi mở `RecurringBookingScreen`. Chọn ngày kết thúc để xem lịch và giá từng buổi. `RecurringBookingDetails` dùng chung cho màn đặt thủ công và thẻ agent. Flutter gửi mã báo giá cùng khóa idempotency khi xác nhận. [Kế hoạch](../plans/recurring-booking.md)
- **Review sau thanh toán.** FE gửi đúng `POST /api/reviews`. Nút đánh giá vẫn bật khi `canReview: false`. Màn chi tiết nhận được `trangThaiCheckIn: null` từ chặng dịch vụ đi kèm. Một số nhãn vẫn dùng mã check-in hoặc nội dung tĩnh. Dialog cho chọn nửa sao, trong khi Java chỉ nhận sao nguyên từ 1 đến 5. `ReviewVote` còn gửi `user_id`. Java lấy danh tính từ JWT. [Hợp đồng review](../plans/paid-court-reviews.md)
- **Khoảng cách thực.** FE đã gửi tọa độ do Geolocator lấy khi khách chọn Sân gần tôi. Cấu hình là `LocationAccuracy.low`, timeout 10 giây và cache trong bộ nhớ 5 phút. Nút thử lại và làm mới có thể bỏ cache. FE hiện hiển thị theo số Java trả về. Đợt kiểm DB dev trước đó cho thấy 24/24 sân trùng tọa độ mẫu và Java làm tròn trước khi lọc bán kính. Cần kiểm độ chính xác và độ mới của vị trí trên thiết bị thật. [Báo cáo khoảng cách](../plans/distance-accuracy.md)
- **Công cụ tra cứu trong chat.** `AssistantPanel` dùng `LocationService` khi khách bấm “Sân gần tôi” hoặc “Dùng vị trí”. `AssistantRepository` đưa `location` vào yêu cầu chữ và voice trong panel có bật chia sẻ. Phản hồi `tool.games` mở chi tiết Xé vé từ thẻ chat. `BookingProposalCard` nhận ảnh và hồ sơ sân trong `proposal.court` rồi hiển thị cạnh giờ, giá và nút xác nhận. [Hợp đồng tools](../agent-tools.md)
- **Voice.** Mic cạnh ô nhập ghi WAV tối đa 30 giây rồi gọi `/voice/chat` với lịch sử chung. Phiên âm và câu trả lời được thêm vào cùng provider. App phát audio nếu API trả WAV. Nút voice trên thẻ gửi mã xác nhận riêng, kiểm lại mã và phiên khách trước khi gọi luồng tạo đơn cũ. [Hợp đồng voice](../voice.md)
- **Dịch vụ và giá trên màn thanh toán.** `CourtAddonMenu` xem menu. `PaymentScreen` yêu cầu quote thành công và hiện mục đã chọn, giá sân, giá dịch vụ và tổng. Giá đổi trả 409 để app báo giá lại và khách xác nhận lại. MoMo nhận tổng từ đơn đã lưu. `BookedAddonsPanel` xem các mục đã đặt trong lịch sử. [Hợp đồng và cấu hình menu](../plans/court-services.md)
- **Thanh toán từ trợ lý.** `BookingPaymentCard` mở `MomoPaymentDialog` dùng chung với `PaymentScreen`. Sau xác nhận đặt sân, provider nhận mã đơn hoặc danh sách mã của chuỗi. Chat chữ và voice có thể trả `tool.payment` để hiện số tiền và trạng thái của đơn cũ. `PaymentRepository` lấy mã giao dịch từ phản hồi Java và poll đến khi Java báo kết quả. [Kế hoạch thanh toán](../plans/assistant-payment.md)

## Kiểm chứng FE

Chạy từ `app_dat_san_master/` sau khi dependency sẵn sàng.

```powershell
flutter test --no-pub
flutter analyze --no-pub
```

`test/` có test lỗi API, widget trạng thái và luồng gửi/chốt proposal bằng repository giả. Harness `evals/run.cmd --scope all` ở gốc chạy Java, Python và chat eval. Kiểm FE bằng Flutter riêng. Kiểm GPS, đăng nhập, tạo đơn, thanh toán, FCM và voice từ thiết bị cần điều kiện tích hợp tương ứng.

Kết quả khảo sát 24/11/2026. `flutter test --no-pub` qua 24 test, `flutter analyze --no-pub` không báo vấn đề. Chưa chạy các luồng qua app trên thiết bị.

Đợt đối chiếu sau đó chạy lại 24 test Flutter và 5 ca dữ liệu giả lập để xác nhận JSON chat, tham số và định dạng khoảng cách, nút đánh giá, check-in rỗng và payload nửa sao. Cả 29 ca chạy thành công. Các ca tái hiện lỗi xác nhận hiện trạng cần sửa. Suite Java, Python và chat eval cũng qua. Không có phép thử GPS hoặc MoMo từ thiết bị trong đợt này.

## Xem Flutter trên web ở máy dev

Build trong `app_dat_san_master/` với SDK Flutter của dự án. Gateway ở gốc workspace phục vụ `build/web`, chuyển API Java tới `8080` và chat/voice tới `8000`. Chạy backend tương ứng trước khi thử các luồng gọi API. Firebase được khởi tạo trên Android và iOS. Push trên web cần bổ sung cấu hình Firebase Web.

```powershell
flutter build web --release --no-pub --no-web-resources-cdn --pwa-strategy=none `
  --dart-define=API_HOST=127.0.0.1 --dart-define=API_PORT=5173 `
  --dart-define=AI_HOST=127.0.0.1 --dart-define=AI_PORT=5173 `
  --dart-define=ENABLE_API_LOG=false
Set-Location ..
.\ai-service\.venv\Scripts\python.exe .\harness\serve_flutter_web.py --port 5173
```

Mở [Flutter Web cục bộ](http://127.0.0.1:5173/).

Khi cổng 5173 đã được dùng, chọn 5174 cho `API_PORT`, `AI_PORT` và `--port` rồi mở [Flutter Web cổng 5174](http://127.0.0.1:5174/).

Khi AI service lắng nghe ở cổng 8001, chạy gateway với `--ai-port 8001`. Bản Web gọi qua cổng của gateway. Với APK chạy trên emulator, dùng `--dart-define=AI_PORT=8001`.
