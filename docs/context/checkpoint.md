# Checkpoint — ngữ cảnh bàn giao

## 08/12/2026 · Pilot AWS 2 EC2 + HTTPS (`https://sportgo-api.ddnsfree.com/`) đã chạy ổn định

- **EC2 BE (`13.236.195.44`, `t3.medium`, 24 GB EBS + 4 GB Swap):** 4 container `datsan-mssql` (SQL Server 2022 đã restore `appDatSan`), `datsan-qdrant`, `datsan-backend` (`8080`), `datsan-ai` (`8001`).
- **EC2 FE (`32.237.76.176`):** `datsan-frontend` (Flutter Web release + Nginx same-origin proxy) + `datsan-caddy` ([Caddyfile](file:///d:/demo/deploy/Caddyfile), [docker-compose.fe.ssl.yml](file:///d:/demo/deploy/docker-compose.fe.ssl.yml)) đã cấp chứng chỉ SSL Let's Encrypt cho **`https://sportgo-api.ddnsfree.com/`**.
- **Kiểm chứng thực tế:** Đăng nhập, danh sách sân, AI Agent và HTTPS đều đã thông và chạy thành công trên môi trường Pilot.

## 08/12/2026 · Chuẩn bị hạ tầng Deploy Pilot 2 EC2 (Docker Multi-Stage)

- **Multi-stage Dockerfiles:**
  - Java BE ([demo/Dockerfile](file:///d:/demo/demo/Dockerfile)): `maven:3.9.9-eclipse-temurin-21-alpine` → `eclipse-temurin:21-jre-alpine` non-root + healthcheck `/api/sans`.
  - Python AI ([ai-service/Dockerfile](file:///d:/demo/ai-service/Dockerfile)): `python:3.12-slim` build `venv` (`pyodbc`) → runtime cài `msodbcsql18` + `uvicorn` port `8001` + healthcheck `/healthz`.
  - Flutter Web + Nginx ([app_dat_san_master/Dockerfile](file:///d:/demo/app_dat_san_master/Dockerfile), [nginx.conf.template](file:///d:/demo/app_dat_san_master/nginx.conf.template)): `ghcr.io/cirruslabs/flutter:3.29.3` build release với `API_HOST=same-origin`, `AI_HOST=same-origin` → `nginx:1.27-alpine` proxy `/api/` (gồm `/api/realtime/` SSE không buffer) và `/chat`, `/chat/stream`, `/voice/` sang EC2 BE (`16.179.162.60`).
- **Same-origin Web ([app_config.dart](file:///d:/demo/app_dat_san_master/lib/core/config/app_config.dart)):** hỗ trợ `API_HOST=same-origin` / `AI_HOST=same-origin` trả `Uri.base.origin` trên Web.
- **Orchestration & PowerShell Deploy (`deploy/`):** [docker-compose.be.yml](file:///d:/demo/deploy/docker-compose.be.yml), [docker-compose.fe.yml](file:///d:/demo/deploy/docker-compose.fe.yml), [.env.be.example](file:///d:/demo/deploy/.env.be.example), [Caddyfile.example](file:///d:/demo/deploy/Caddyfile.example), [deploy-be.ps1](file:///d:/demo/deploy/deploy-be.ps1), [deploy-fe.ps1](file:///d:/demo/deploy/deploy-fe.ps1), [deploy/README.md](file:///d:/demo/deploy/README.md).
- **Kiểm chứng:** `flutter analyze --no-pub` sạch (0 issues). Chưa SSH thật lên EC2 (`16.179.162.60`, `32.237.76.176`) do chờ người dùng cung cấp đường dẫn `key.pem` và chạy script trong PowerShell.

## 08/12/2026 · Sửa Vị trí trình duyệt & Mic ghi âm Web

- **Mic ghi âm trên Web ([voice_recorder_backend.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/data/voice_recorder_backend.dart), [voice_recorder_io.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/data/voice_recorder_io.dart), [voice_recorder_web.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/data/voice_recorder_web.dart), [voice_media.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/data/voice_media.dart)):**
  - Tách phần lưu/đọc bản ghi qua conditional export (`if (dart.library.js_interop)`) để loại bỏ hoàn toàn `dart:io` (`Directory.systemTemp`, `File`, `Platform.pathSeparator`) khỏi bản Web — trước đó gọi mic trên trình duyệt bị văng `UnsupportedError` ngay khi mở thư mục tạm.
  - Bản Web dùng `record` (`AudioEncoder.wav`, 16kHz mono, `path: ''`), nhận `blob:` URL khi dừng, tải byte bằng `http.get` và giải phóng `URL.revokeObjectURL`; bọc `play()` chống lỗi autoplay.
  - Cập nhật [voice.py](file:///d:/demo/ai-service/app/api/voice.py): nâng `history` `max_length=30` và hỗ trợ `session_id` đồng bộ với `/chat`.
- **Vị trí trên Trình duyệt ([location_service.dart](file:///d:/demo/app_dat_san_master/lib/core/services/location_service.dart), [web_env.dart](file:///d:/demo/app_dat_san_master/lib/core/services/web_env.dart), [assistant_panel.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/presentation/widgets/assistant_panel.dart)):**
  - Tách luồng `_layViTriWeb()`: kiểm tra `window.isSecureContext`, bỏ `isLocationServiceEnabled()` (không tin cậy trên Web), dùng `WebSettings(accuracy: LocationAccuracy.low, timeLimit: 15s, maximumAge: 5m)` và tự retry 1 lần với `accuracy: medium, maximumAge: 10m` nếu thiết bị/Windows trả `POSITION_UNAVAILABLE` hoặc timeout.
  - Bổ sung `LocationFailure.unavailable` & `LocationFailure.insecureContext` với thông báo rõ ràng; thêm `datViTriThuCong(lat, lng)` và nút **"Chọn khu vực"** ngay trong `AssistantPanel` khi máy tính bàn không trả về tọa độ từ OS.
- **Kiểm chứng:** `pytest -q` (**107/107 passed**), `flutter analyze --no-pub` (**0 issues**), `flutter build web --release` thành công.

## 07/12/2026 · Nâng cấp RAG (Parent-Child Chunking, Hybrid Search, Metadata) & Working Memory AI Agent

- **Chunking & Metadata ([sources.py](file:///d:/demo/ai-service/app/ingest/sources.py), [vectorstore.py](file:///d:/demo/ai-service/app/vectorstore.py), [retrieval.py](file:///d:/demo/ai-service/app/retrieval.py)):**
  - Chuyển `san_profile` sang **Parent-Child Aspect Chunking**: mỗi sân sinh 3 chunk tập trung (`san:{id}:overview`, `san:{id}:amenities`, `san:{id}:pricing`) cùng trỏ về `parent_doc_id = "san:{id}"` và mang `summary_text` đầy đủ để tránh mất ngữ cảnh khi LLM trả lời.
  - Sửa lỗi đơn vị giá trong `_price_sentences`: ghi rõ `/ô 30 phút` và quy đổi `/giờ` (`price * 2`); lấy thêm `hotline`, `latitude`, `longitude`, điểm đánh giá thực tế từ `danhGia` (`rating_avg`, `review_count`) và dịch vụ từ `court_addon`.
  - Bổ sung payload schema phong phú & tạo Qdrant payload index (`parent_doc_id`, `chunk_type`, `san_id`, `district_folded`, `amenity_tags`, `min_price_30m`, `max_price_30m`, `rating_avg`, `topic`, `tags`).
- **Hybrid Search & Reranking ([hybrid.py](file:///d:/demo/ai-service/app/hybrid.py)):**
  - Kết hợp Dense Vector + BM25 (unigram + bigram tiếng Việt đã bỏ dấu, lọc stopword) qua **Reciprocal Rank Fusion (RRF)** + **Metadata Boost** (quận/huyện chuẩn hóa, `amenity_tags`, `aspect_hint`, ngân sách, giá rẻ/sao cao) + **Parent-Child Deduplication**.
- **Fuzzy Catalog Lookup & Cache ([catalog.py](file:///d:/demo/ai-service/app/tools/catalog.py), [booking_api.py](file:///d:/demo/ai-service/app/clients/booking_api.py)):**
  - Khắc phục lỗi agent không tìm ra sân khi người dùng gõ kèm từ thừa (*"sân pickleball cầu giấy hà nội"*, *"tìm sân có mái che"*) bằng `_score_club` đa tiêu chí và cache `/api/sans` 30 giây.
- **Session Working Memory & Context ([memory.py](file:///d:/demo/ai-service/app/memory.py), [chat_models.py](file:///d:/demo/ai-service/app/api/chat_models.py), [main.py](file:///d:/demo/ai-service/app/api/main.py), [nodes.py](file:///d:/demo/ai-service/app/graph/nodes.py), [prompts.py](file:///d:/demo/ai-service/app/graph/prompts.py), [assistant_repository.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/data/assistant_repository.dart), [assistant_provider.dart](file:///d:/demo/app_dat_san_master/lib/features/assistant/presentation/providers/assistant_provider.dart)):**
  - Thêm `SessionMemoryStore` (LRU 500 phiên, TTL 2 giờ) giữ tên sân, quận, tiện ích, giờ quen và mã đơn gần nhất xuyên suốt phiên qua `session_id` (kể cả khi vượt quá cửa sổ 8 lượt của `HISTORY_TURNS`), đồng thời nâng `_maxHistoryTurns` phía Flutter lên 16.
  - Cải thiện prompt `ROUTER` (cho phép chuẩn hóa không dấu/viết tắt từ lượt đầu) và `ADVISORY` (trình bày gạch đầu dòng rõ ràng, đối chiếu đủ dữ liệu).
- **Kiểm chứng:**
  - `pytest -q` (`ai-service`): **107/107 passed** (gồm 5 test mới trong [test_rag_hybrid_memory.py](file:///d:/demo/ai-service/tests/test_rag_hybrid_memory.py)).
  - AI Service `:8001` đã khởi động lại; `flutter analyze --no-pub` & `flutter build web --release` đã build lại bản mới nhất.
  - **Lưu ý vận hành Qdrant:** Do proxy sandbox chặn cổng `6333`, cần chạy lệnh sau trong PowerShell ngoài sandbox để tái nạp Qdrant với schema chunk & index mới:
    `Set-Location d:\demo\ai-service; .\venv\Scripts\python.exe -m app.ingest.run_ingest` (hoặc Python `.venv`).

## 07/12/2026 · Chọn slot trực tiếp real-time (`SELECTING`) & Tạm khóa 10 phút (`LOCKED`)

- **Backend Java (`demo/`):**
  - Tạo [SlotPresenceService.java](file:///d:/demo/demo/src/main/java/com/example/demo/service/SlotPresenceService.java): quản lý trạng thái in-memory an toàn đa luồng theo cơ sở (`SELECTING` TTL 60s, `LOCKED` TTL 10 phút), dọn giữ chỗ hết hạn định kỳ mỗi 10s, kiểm tra xung đột nguyên tử (kể cả so với lịch đã đặt trong DB), và phát sự kiện SSE `slot_presence` qua `RealtimeEventHub`.
  - Cập nhật [RealtimeController.java](file:///d:/demo/demo/src/main/java/com/example/demo/controller/RealtimeController.java) & [SecurityConfig.java](file:///d:/demo/demo/src/main/java/com/example/demo/security/SecurityConfig.java): thêm `GET /api/realtime/clubs/{clubId}/holds`, `POST .../holds/select`, `POST .../holds/lock` (trả `409 Conflict` nếu bị trùng), `POST .../holds/release`.
  - Cập nhật [RealtimeBookingListener.java](file:///d:/demo/demo/src/main/java/com/example/demo/event/listener/RealtimeBookingListener.java): gỡ hold tạm khi đơn thật vừa commit vào DB.
  - Thêm [SlotPresenceServiceTest.java](file:///d:/demo/demo/src/test/java/com/example/demo/service/SlotPresenceServiceTest.java).
- **Frontend Flutter (`app_dat_san_master/`):**
  - Cập nhật [api_endpoints.dart](file:///d:/demo/app_dat_san_master/lib/core/network/api_endpoints.dart), tạo [slot_hold_repository.dart](file:///d:/demo/app_dat_san_master/lib/features/booking/data/slot_hold_repository.dart).
  - Cập nhật [slot_picker_screen.dart](file:///d:/demo/app_dat_san_master/lib/features/booking/presentation/screens/slot_picker_screen.dart): mỗi tab có `clientId` UUID riêng, lắng nghe SSE `slot_presence`, hiển thị 2 trạng thái mới trên lưới & chú thích (**Đang chọn** màu cam icon người, **Tạm khóa 10p** màu tím icon đồng hồ khóa — không cho người khác chạm chọn), heartbeat 25s khi đang chọn, bấm **Tiếp theo** gọi atomic lock 10 phút trước khi sang [booking_info_screen.dart](file:///d:/demo/app_dat_san_master/lib/features/booking/presentation/screens/booking_info_screen.dart) (có banner đếm ngược `MM:SS`), và tự giải phóng hold khi quay lại hoặc rời màn hình.
- **Kiểm chứng:**
  - `mvnw.cmd -o package` (`demo/`): **34/34 unit test Java passed** (gồm 4 test mới trong `SlotPresenceServiceTest`).
  - `flutter analyze --no-pub`: **0 issues**; `flutter build web --release --dart-define=API_HOST=127.0.0.1 --dart-define=API_PORT=5173 --dart-define=AI_HOST=127.0.0.1 --dart-define=AI_PORT=5173` thành công.
  - Test E2E 2 client qua Gateway `http://127.0.0.1:5173`: `SELECTING` SSE (`0.118s`), từ chối User B chọn trùng, `LOCKED` 10 phút SSE (`0.039s`), từ chối User B khóa trùng (`409`), `RELEASE` SSE (`0.019s`) — đều **PASS**.
  - Kiểm tra Chrome thật qua 2 tab song song tại `http://127.0.0.1:5173`: Tab 2 chạm `A1 · 08:00` -> Tab 1 đổi ngay sang **Đang chọn** bên cạnh **Tạm khóa 10p** (`A1 · 08:30`); bấm **Tiếp theo** ở `A1 · 09:00` chuyển sang `BookingInfoScreen` hiện `"Đang tạm khóa khung giờ cho bạn · còn 09:59"`, quay lại tự nhả khóa (`200 OK`).
  - Lưu ý môi trường: `flutter test` trong terminal sandbox vẫn bị proxy chặn WebSocket nội bộ của `flutter_tester` (`403`).

## 07/12/2026 · Kiểm tra luồng AI Agent (4 nhánh + Streaming SSE)

- **Đã sửa:**
  - [nodes.py](file:///d:/demo/ai-service/app/graph/nodes.py) & [build.py](file:///d:/demo/ai-service/app/graph/build.py): Bổ sung `_safe_search` và graceful fallback khi Qdrant gián đoạn (`data/faq.yaml` cho nhánh `faq`, `BookingApiClient.list_clubs()` cho nhánh `advisory` và `booking`).
  - [schema.py](file:///d:/demo/ai-service/app/tools/schema.py): Đổi `FindCourts.query`, `CourtAvailability.field_name`, `FindCommunityGames.query` sang `OptionalSearchText` để không từ chối chuỗi rỗng `""` do LLM trả về khi hỏi `"Tìm sân gần tôi"`.
- **Kiểm chứng:**
  - `pytest -q` (`ai-service`): **102/102 passed** (gồm 3 test mới trong `tests/test_graph.py` kiểm chứng fallback FAQ, Advisory, Booking khi Qdrant lỗi).
  - Qua Gateway `http://127.0.0.1:5173` và Chrome Browser (`AssistantPanel`): `POST /chat/stream` hoạt động mượt cho nhánh `faq` (`Làm thế nào để đặt sân?`), router định tuyến đúng cả 4 nhánh (`faq`, `advisory`, `tools`, `booking`).
  - **Giới hạn môi trường terminal sandbox:** Proxy hệ thống trong terminal chặn Qdrant (`6333 -> 403`) và trả `400` khi `httpx` của tiến trình AI Service gọi `127.0.0.1:8080`, nên các lượt E2E cần đọc danh mục Java (`find_courts`, `booking` proposal) chỉ xác minh đầy đủ logic qua 102 unit test Python; khi bạn tự bật AI Service trong PowerShell bình thường (không bị proxy sandbox), AI Service sẽ gọi thẳng Qdrant `:6333` và Java `:8080`.

## 07/12/2026 · Sửa Real-time SSE Web, lỗi Check-in/Notification và Kiểm thử E2E Phase 1, 3, 4

Đã rà soát, sửa triệt để các lỗi phát hiện khi kiểm tra thực tế và chạy kiểm chứng End-to-End qua Gateway `http://127.0.0.1:5173`:

- **Sửa Real-time SSE trên Flutter Web (`app_dat_san_master/`, `demo/`, `ai-service/`, `harness/`):** Thay `http.Client().send()` (vốn bị `BrowserClient` chặn chờ đóng XHR mới trả dữ liệu) bằng transport streaming đọc tăng dần qua `XMLHttpRequest.onprogress` (`sse_stream_web.dart` / `sse_stream_io.dart` / `sse_stream_transport.dart`). Bổ sung comment đệm 2KB khi mở SSE ở `RealtimeEventHub` & `/chat/stream` để flush ngay bộ đệm trình duyệt; `serve_flutter_web.py` gắn `Cache-Control: no-cache, no-store` cho SSE và `no-store` cho API JSON. `SlotPickerScreen` bổ sung fallback polling 8s khi SSE ngắt và làm mới ngay khi nối lại; `RecurringBookingService` phát sự kiện `SLOT_LOCKED` sau commit.
- **Sửa Check-in/Hủy đơn Chủ sân (`demo/`):** `OwnerPortalService.requireOwnedBooking` bổ sung đủ `b.checked_in_at, b.owner_note` vào câu `SELECT` (khắc phục lỗi SQL khi Check-in/Ghi chú/Hủy đơn).
- **Sửa lưu Thông báo sau commit (`demo/`):** `NotificationServiceImpl.createAndSendNotification` thêm `@Transactional(propagation = Propagation.REQUIRES_NEW)` để `BookingNotificationListener` (`AFTER_COMMIT`) ghi thành công vào bảng `notifications` và `notification_outbox`.
- **Siết bảo mật Chủ sân cũ & NULL-safety (`demo/`):** `SecurityConfig` khóa `/api/chu-san/**` và `/api/fcm/**` theo `hasRole("OWNER")`; `ChuSanController` và `ChuSanFcmController` kiểm `OwnerPrincipal`; `BookingDetailRepository` bọc `COALESCE(..., 'CONFIRMED')`.

**Kiểm chứng:** 30/30 test Java (`mvnw.cmd -o package`), 99/99 test Python (`pytest`), `flutter analyze --no-pub` sạch (0 issues), `flutter build web --release` thành công. Kiểm thử tích hợp E2E qua `http://127.0.0.1:5173` đạt 9/9 nhóm ca thật (`Phase1-Security-401`, `Phase1-Distance`, `Phase1-RoleAndOwnership-403`, `Phase4-OwnerIsolationAndCRUD`, `Phase1-SlotValidation`, `Phase1-HoldTTL-And-Notifications`, `Phase3-SlotSSE(lock=0.071s, release=0.027s)`, `Phase4-CheckIn-Note-Cancel`, `Phase3-AIStream`), và Chrome Browser xác nhận `SlotPickerScreen` mở 1 kết nối SSE `200 OK` ổn định. Lưu ý: trên môi trường terminal có proxy chặn cổng Qdrant `6333` nên `/chat/stream` kiểm thử qua nhánh tool (Java `8080`).

## 07/12/2026 · Giai đoạn 4 (Cổng Quản Trị Chủ Sân riêng biệt — Owner Portal)

Đã hoàn thành giao diện và hệ thống quản trị tách biệt hoàn toàn cho Chủ sân (phạm vi khóa chặt theo `san.chu_san_id` từ JWT `ROLE_OWNER`):

- **Thống nhất JWT Chủ sân & Bảo mật (`demo/`):** `JwtTokenProvider.generateOwnerToken` ký cùng chuẩn HS256 với claim `role=OWNER` và `ownerId`; `JwtAuthenticationFilter` xác thực thành `OwnerPrincipal` với `ROLE_OWNER`; `SecurityConfig` yêu cầu `.hasRole("OWNER")` cho `/api/owner/**` (khách hàng gọi sẽ bị chặn `403`, ẩn danh trả `401`).
- **Migration `016_owner_portal_enhancements.sql` (đã áp dụng lên `appDatSan`):** Bổ sung `danhGia.owner_reply`, `owner_replied_at`, `booking.owner_note`, `checked_in_at`, `san.hotline`.
- **API Chủ sân (`OwnerPortalController`, `OwnerPortalService`):**
  - `GET /api/owner/dashboard` (KPI hôm nay/tháng, doanh thu 7 ngày, đánh giá TB, đơn gần đây)
  - `GET/POST/PUT /api/owner/clubs` (xem, tạo cơ sở mới kèm sân con mặc định, sửa thông tin/hotline/trạng thái mở-đóng)
  - `GET /api/owner/bookings`, `PUT /bookings/{id}/check-in`, `PUT /bookings/{id}/note`, `PUT /bookings/{id}/cancel` (tự phát SSE `SLOT_RELEASED` nhả slot real-time)
  - `GET /clubs/{id}/pricing`, `POST /clubs/{id}/fields`, `POST /clubs/{id}/time-slots`, `PUT/DELETE /time-slots/{id}`
  - `GET/POST /clubs/{id}/addons`, `PUT/DELETE /addons/{id}`
  - `GET /api/owner/reviews`, `PUT /reviews/{id}/reply`
- **Giao diện Flutter Chủ sân (`lib/features/owner/`):** `OwnerTokenStorage` (lưu token riêng `owner_auth_token`, không lẫn phiên khách), `OwnerRepository`, `OwnerAuthScreen` (Đăng nhập/Đăng ký Chủ sân, lối vào từ `LoginScreen` và `ProfileScreen`), `OwnerShellScreen` (Desktop Sidebar / Mobile BottomNav) gồm 5 tab: Tổng quan, Đơn & Check-in, Cơ sở sân, Sân con & Giá, Dịch vụ & Đánh giá.

**Kiểm chứng:** 29/29 unit test Java (`mvnw.cmd -o package`, gồm 3 test mới `OwnerPortalTest`), 99/99 test Python (`pytest`), `flutter analyze --no-pub` sạch (0 issues), `flutter build web --release` thành công. BE `:8080`, AI `:8001`, FE Web `:5173` đang chạy bản mới nhất.

## 07/12/2026 · Giai đoạn 1 (Nền tảng, Hold TTL, Bảo mật, Outbox, Thông báo) & Giai đoạn 3 (Real-time SSE & AI Streaming)

Đã hoàn thành song song Giai đoạn 1 và Giai đoạn 3 (giữ nguyên phần Qdrant/RAG theo yêu cầu người dùng):

- **Hold Slot TTL & Validation đặt sân (`demo/`):** Migration `015_booking_hold_ttl_and_outbox.sql` đã áp dụng lên `appDatSan`. Đơn `MOMO` tạo ở trạng thái `PENDING_PAYMENT` với hạn giữ chỗ 15 phút (`expires_at`), tự động chuyển `CONFIRMED` khi `PAID` và tự động nhả slot (`EXPIRED`) qua `BookingExpirationJob` mỗi phút (kèm sự kiện `BookingExpiredEvent`). `BookingDetailRepository` loại trừ đơn `EXPIRED`/`CANCELLED` và hold quá hạn. `PricingServiceImpl` kiểm tra cấu trúc ô 30 phút, `timeStart < timeEnd`, cấm trùng ô; `BookingSchedule` chặn đặt khung giờ quá khứ theo múi giờ Việt Nam.
- **Khoảng cách & Bảo mật API (`demo/`):** `SanController` chặn `NaN`/`Infinity` trả `400`; `SanRepository` lọc bán kính và sắp xếp trước khi làm tròn. `SecurityConfig` bỏ `permitAll()` ở `/api/users/**` và `/api/fcm/**`, yêu cầu JWT cho `/api/notifications/**`, `/api/realtime/direct`, `/api/realtime/groups/**`; `UserController` chỉ cho chủ JWT cập nhật FCM token của mình; `GlobalExceptionHandler` ẩn chi tiết lỗi nội bộ khi trả `500`.
- **Notification Outbox & Màn hình Thông báo (`demo/`, `app_dat_san_master/`):** `BookingNotificationListener` và `PaymentNotificationListener` chuyển sang `@TransactionalEventListener(AFTER_COMMIT, fallbackExecution = true)`; `NotificationServiceImpl` lưu bảng `notifications` và xếp hàng `notification_outbox` để `NotificationOutboxWorker` gửi FCM bất đồng bộ có retry backoff. Mở lại `NotificationController` (`GET /api/notifications`, `PUT /{id}/read`, `PUT /read-all`) và nối thật vào `NotificationScreen`.
- **Real-time SSE (`demo/`, `harness/serve_flutter_web.py`, `app_dat_san_master/`):** Thêm `RealtimeEventHub`, `RealtimeController` (`/api/realtime/clubs/{id}/schedule`, `/api/realtime/direct`, `/api/realtime/groups/{id}`), `RealtimeBookingListener`, phát sự kiện sau commit từ `SocialService` và `CommunityGroupService`. Gateway `serve_flutter_web.py` hỗ trợ stream `text/event-stream` và route `/chat/stream`. Flutter thêm `SseClient` nối vào `SlotPickerScreen`, `DirectChatScreen`, `GroupChat` (giảm polling dự phòng xuống 30s khi SSE kết nối).
- **AI Streaming SSE (`ai-service/`, `app_dat_san_master/`):** Thêm `POST /chat/stream` phát sự kiện `status`, `token`, `done` giữ nguyên hợp đồng `ChatResponse` (giữ `POST /chat` tương thích ngược). `AssistantRepository.sendStream` và `AssistantProvider` hiển thị chữ dần theo thời gian thực có fallback tự động về `/chat`.

**Kiểm chứng:** 26/26 test Java (`mvnw.cmd -o package`, gồm 5 test mới `Phase1AndRealtimeTest`), 99/99 test Python (`pytest`, gồm `test_chat_stream.py`), `flutter analyze --no-pub` sạch (0 issues), `flutter build web --release` thành công. `flutter test` chưa chạy trực tiếp trong terminal do môi trường proxy chặn WebSocket loopback; cần kiểm thủ công trực tiếp trên trình duyệt tại `http://127.0.0.1:5173` (BE `:8080`, AI `:8001`, FE `:5173`).

## 05/12/2026 · Thanh toán MoMo từ trợ lý

Chat chữ và voice thêm tool `booking_payment` để đọc tổng và trạng thái theo mã đơn. Sau khi xác nhận đặt sân, Flutter hiện nút MoMo cho đơn lẻ hoặc danh sách thanh toán từng buổi của đơn định kỳ. Hộp QR và mở MoMo dùng chung với màn đặt thủ công. Java kiểm chủ đơn và lấy số tiền đã lưu, giữ cùng mã nếu đang chờ hoặc gặp lỗi mạng, rồi cập nhật theo kết quả cổng. [Kế hoạch và hợp đồng](../plans/assistant-payment.md)

Thay đổi chính nằm ở `PaymentServiceImpl`, `PaymentController`, `ai-service/app/tools/payment.py`, `BookingPaymentCard` và `MomoPaymentDialog`. Dùng schema SQL hiện có. Java cổng 8080, AI cổng 8001 và Web cổng 5173 phục vụ bản mới.

98 test Python, 4 chat eval, 20 test Java và 65 test Flutter đạt. Flutter analyze sạch, Web build thành công. SQL Server tạm và gateway giả lập qua ca cạnh tranh, sai quyền, callback và retry. Qwen thật đã tra đúng mã đơn trực tiếp và câu tham chiếu đến đơn vừa đặt. Giao dịch tiền thật và IPN từ URL public chưa kiểm. [Báo cáo harness](../../.harness/runs/20261205-064811-284172-verify/verify.json)

## 05/12/2026 · Đặt sân định kỳ hằng tuần

Flutter mở **Lặp hằng tuần** từ lưới chọn giờ và hiển thị ngày, giá, trạng thái từng buổi trước khi xác nhận. Agent dùng cùng API báo giá để dựng `proposal.recurring`. Câu dặn như “thứ Tư hàng tuần” dùng thứ trong câu khách nói để tính ngày đầu. Nút xác nhận và xác nhận qua voice đều đi qua Java. [Kế hoạch](../plans/recurring-booking.md)

Java giữ khóa trên cùng dòng cơ sở cho giao dịch đặt lẻ và đặt chuỗi. Chuỗi 2–26 buổi dùng cùng sân con và khung giờ, trả tại sân theo từng buổi. Giá và lịch được kiểm lại trước khi ghi. Khóa retry trả lại biên nhận đã lưu. Migration 014 đã áp dụng cho `appDatSan`. Java chạy cổng 8080, AI cổng 8001 và bản Web mới qua cổng 5173.

Đạt 93 test AI, 4 chat eval, 20 test Java và 63 test Flutter. `flutter analyze` sạch. Kiểm thử trên bản sao SQL Server xác nhận khóa cạnh tranh giữa đặt lẻ và chuỗi, giá đổi, retry và rollback sau lỗi ở buổi sau. Qwen thật báo đúng chuỗi thứ Tư hai tháng từ tên sân trong history. [Báo cáo kiểm thử](../../.harness/runs/20261205-061657-666664-verify/verify.json)

## 05/12/2026 · Thời tiết và quãng đường trong trợ lý

Agent có `court_weather` và `court_distance` trên cùng luồng chat chữ/voice. WeatherAPI.com nhận tọa độ sân, GPS hoặc tọa độ đại diện của quận/huyện. Java phân giải địa danh qua VietMap và lấy quãng đường, thời gian theo tuyến xe máy hoặc ô tô. Khi thiếu tuyến, Java trả khoảng cách đường chim bay có nhãn riêng. Khi xem đề xuất đặt sân, AI bổ sung dự báo theo khung báo giá nếu có. [Kế hoạch](../plans/agent-weather-travel.md) · [Hợp đồng tool](../agent-tools.md)

Java cổng 8080 và AI Qwen cổng 8001 đã phục vụ bản mới qua gateway Web cổng 5173. Kiểm chứng 91 test AI, 4 chat eval và 18 test Java đạt. Đã gọi dự báo theo tọa độ thật cho 12 quận theo danh mục hành chính cũ của VietMap, đồng thời thử chat GPS, địa danh, dự báo theo giờ, hỏi kết hợp và ngày ngoài phạm vi. Khóa WeatherAPI hiện trả tới 14 ngày. Phần dự báo kèm đề xuất đã kiểm bằng fixture báo giá, với cả tình huống WeatherAPI thành công và gián đoạn.

## 05/12/2026 · Qwen 3.7 Flash và ngữ cảnh 8 tin nhắn

AI service của bản test chạy `qwen/qwen3.7-flash` qua khóa OpenRouter hiện có và lắng nghe cổng 8001. Chat chữ và phần hội thoại sau phiên âm dùng cùng model. STT và TTS dùng các model âm thanh đã cấu hình. Runtime lấy model chat từ `OPENROUTER_CHAT_MODEL` trong `.env` cục bộ.

`graph/nodes.py` chuyển cùng 8 tin nhắn gần nhất cho router, FAQ, tư vấn, chọn tool, trích và hỏi bù đặt sân. Lịch đặt cá nhân vẫn được lọc. Router có thể tạo `search_query` để Qdrant nhận câu nối tiếp với tên sân hoặc chủ đề đã nói trước đó. [Cấu trúc dữ liệu](../architecture/orchestrator.md)

85 test AI và 4 chat eval đã qua. Kiểm qua app Web trên cổng 5173 với Qwen thật và backend Java thật, cả câu hỏi bảng giá và câu hỏi địa chỉ đều tìm lại được sân nêu trong tin đầu của cửa sổ 8 tin. Hợp đồng voice đã qua test offline.

## 05/12/2026 · Công cụ tra cứu và giao diện đặt sân qua trợ lý

Flutter dùng `LocationService` khi khách chủ động chia sẻ vị trí, gửi chung cấu trúc `location` cho chữ và voice. AI service thêm `court_services`, `find_community_games` và gợi ý khung liền mạch trong `court_availability`. Kết quả Xé vé mở chi tiết theo ID từ Java. Tìm kèo tra tối đa ba trang và hiển thị tối đa năm kết quả. [Kế hoạch và nghiệm thu](../plans/assistant-tools-experience.md) · [Hợp đồng tools và proposal](../agent-tools.md)

`AssistantPanel` có thao tác nhanh và khu vực ghi âm/GPS. `BookingProposalCard` hiển thị hồ sơ sân tùy chọn lấy từ danh mục Java theo `clubId`, thời lượng theo số ô 30 phút, giá từ quote và xác nhận qua nút hoặc voice. App gửi `expectedTotalPrice` khi tạo đơn. AI chỉ đọc và báo giá, Flutter gọi Java sau xác nhận.

Kiểm chứng offline đã qua 83 test Python, 4 chat eval, 14 test Java và 60 test Flutter. Analyzer sạch. Bản Flutter Web release đã mở trên Chrome ở chiều rộng 390 px, gửi chat đến máy chủ fixture và tải ảnh vào thẻ đặt sân. GPS, mic, ảnh danh mục và dữ liệu thật còn cần kiểm với thiết bị và backend đang chạy.

## 26/11/2026 · Bộ lọc góc phải bản đồ và cờ Trang chủ

`CourtDirectoryMapScreen` đặt hai ô chữ nhật bo góc ở phía trên bên phải bản đồ. Ô **Môn thể thao** mặc định Pickleball. Ô **Sân** dùng danh mục theo môn đang chọn. Chọn một sân hiện ghim tương ứng và đưa camera về ghim. Chọn **Tất cả sân** hiện lại kết quả theo môn. `HomeScreen` hiển thị ảnh cờ Việt Nam và Vương quốc Anh dạng tài nguyên của app ở cuối hàng logo. [Kế hoạch](../plans/court-discovery-map.md#bộ-lọc-góc-phải-và-cờ-trang-chủ)

57 test Flutter qua, analyzer sạch. Đã kiểm lọc sân, đổi môn, về danh sách tất cả, mở chi tiết và vị trí hai lá cờ trên Trang chủ. Harness Java/Python/chat eval đạt. Bản Web cổng 5174 trả tài nguyên mới, hai cờ PNG và tile thật. APK x64 đã cài và mở trên `emulator-5554`.

## 26/11/2026 · GPS và bản đồ tìm sân trên Trang chủ

Ô tìm sân thu gọn, hai nút bên phải mở **Sân gần tôi** và **Bản đồ sân**. GPS dùng `LocationService` và thứ tự khoảng cách do Java trả về. Khi từ chối quyền, app hiển thị lời nhắc và danh sách sân. `CourtDirectoryMapScreen` mở bộ lọc Pickleball trên bản đồ đường phố, hiển thị các điểm tham khảo từ danh mục, gom tọa độ trùng và mở chi tiết từ mỗi điểm. [Kế hoạch](../plans/court-discovery-map.md)

`CourtMapController` phục vụ tile vùng danh mục ở zoom 5–19. Đã kiểm tile VietMap thật, giới hạn vùng và zoom, danh mục API có 24/25 sân có tọa độ và API khoảng cách trả 24 kết quả theo thứ tự. Sân demo thiếu điểm có mặt trong danh sách. 57 test Flutter qua, gồm luồng GPS với vị trí và quyền mô phỏng, bộ lọc, gom điểm và mở chi tiết ở chiều rộng 360 px. Analyzer sạch. Harness qua 14 Java, 79 Python và 4 chat eval. Web cổng 5174 phục vụ build mới. APK x64 đã cài và mở trên `emulator-5554`.

## 26/11/2026 · Làm mới điểm mở chat và bảng giá sân

`AppRoutes.chat` mở `SocialScreen` với dữ liệu bạn bè thật. Danh sách dùng thẻ và avatar chữ cái, chạm thẻ mở hội thoại. `AssistantPanel` có tiêu đề, bong bóng và ô soạn theo cùng tông màu. Khi mở hội thoại mới, chọn gợi ý tìm sân, hỏi giá hoặc đặt sân để điền bản nháp và chỉnh trước khi gửi. Nút mic, lịch sử và thẻ xác nhận tiếp tục dùng `AssistantProvider`.

`CourtDetailScreen` mở `CourtPriceScreen` theo mã và tên cơ sở. Màn dùng `CourtPriceRepository` tải giá Java, nhóm và lọc theo sân con, sắp xếp các khung giờ và hiển thị đơn giá mỗi 30 phút. Lỗi tải có nút thử lại.

Analyzer sạch, 56 test Flutter qua, harness Java/Python/chat eval đạt. Đã xem ảnh dựng bằng Flutter cho khung trợ lý và bảng giá. Web cổng 5174 phục vụ bản build mới và giá thật. Cổng 8000 thuộc dự án khác, AI Đặt sân chạy ở 8001. Đã kiểm `/healthz` cổng 8001 và phản hồi kiểm tra payload của `/chat` qua gateway. APK x64 trỏ AI đến 8001, đã cài và mở trên `emulator-5554`. Công cụ mở trình duyệt báo lỗi kết nối khi kiểm trực tiếp.

## 26/11/2026 · Bản đồ đường phố và giao diện nhắn tin

**Vị trí sân** có hai lớp Đường phố và Vệ tinh. `InteractiveCourtMap` dùng chung camera và giữ tâm, zoom khi chuyển lớp. `CourtMapController` đọc `layer`, `CourtMapService` tải `tm` hoặc `st` qua VietMap và cache theo lớp, zoom, x, y. Lớp mặc định là Vệ tinh. [Kế hoạch](../plans/street-map-chat-refresh.md)

Chat bạn bè và chat nhóm dùng `ConversationView`, `ConversationTitle` và `MessageBubble`. Màu tin gửi và nhận khác nhau, tin được nhóm theo ngày của thiết bị, ô soạn hiển thị trạng thái gửi. Tin ẩn có nhãn riêng. Quyền truy cập, polling, UUID khi gửi lại và tải tin cũ đi qua các API đang dùng.

Flutter analyzer sạch và 52 test qua. Đã kiểm kéo, chụm, chuyển lớp, retry tile và loại thông báo lỗi đến từ lớp trước. Chat qua ca bố cục 320 px, gửi lại, tải cũ, ẩn tin, Unicode và thu hồi quyền nhóm. Harness qua 14 test Java, 79 test Python và 4 chat eval. Tích hợp SQL cô lập qua cả hai lớp thật tại zoom 13, 16, 19, hai ô cạnh nhau và các API cộng đồng. Demo đọc được tin bạn bè và tin nhóm từ Java đang chạy. Đã xem ảnh chat mẫu dựng bằng Flutter.

Web đang chạy tại `127.0.0.1:5174` qua Java `8080`. Cổng 5173 đang phục vụ một dự án khác. APK x64 mới đã cài và mở trên `emulator-5554`. Tài nguyên Web và API đã được đối chiếu qua HTTP. Công cụ mở trình duyệt báo lỗi kết nối khi kiểm trực tiếp.

## 25/11/2026 · Tìm giờ trống nhanh

`SlotPickerScreen` có nút **Tìm giờ trống** ở cạnh ngày đặt, mở `SlotSuggestionsSheet` từ cả chi tiết sân và Đặt lại sân. Khách lọc thời lượng 30–120 phút, giờ bắt đầu và ưu tiên giờ sớm hoặc giá thấp. Tối đa sáu gợi ý theo các mốc bắt đầu khác nhau. Mỗi gợi ý gồm các ô nối tiếp cùng sân con, dùng điều kiện ô trống chung với lưới và cộng giá từng ô. [Kế hoạch](../plans/quick-slot-search.md)

Khi khách chọn, `SlotPickerScreen` tải lại giá và lịch bận, dùng `SelectedSlotProvider` để nạp các ô và mở thông tin đặt sân. Khi ô đã bận hoặc không còn mở, app thông báo và cho chọn lại. Tiếp tục qua báo giá và xác nhận hiện có.

Flutter analyzer sạch và 50 test qua. Hai test mới kiểm lọc và thứ tự ở kích thước mobile, tổng qua hai dải giá, cập nhật giá trước khi đi tiếp, giữ các ô chọn tay khi đóng, lịch vừa bận và gợi ý rỗng. Harness đạt 14 test Java, 79 test Python và 4 chat eval. Kiểm Java thật từ gateway lấy tổng 230.000 đ cho A1 lúc 11:30–12:30 từ 120.000 đ và 110.000 đ. Web `127.0.0.1:5173` đang phục vụ đúng tài nguyên build mới và API lịch. APK x64 đã cài và mở trên `emulator-5554`. Công cụ mở trình duyệt báo lỗi kết nối khi kiểm trực tiếp. Bản thử tích hợp dừng ở báo giá.

## 25/11/2026 · Đặt lại sân từ Lịch sử

**Lịch sử → Chi tiết đơn → Đặt lại sân** mở `SlotPickerScreen` với đúng cơ sở và sân con trước đó. Sân con cũ được xếp đầu khi có giá. Khách có thể chọn sân con khác tại cơ sở. Mỗi lượt mở bắt đầu hôm nay theo giờ Việt Nam, tải bảng giá và lịch bận, rồi khách chọn giờ mới. Đổi ngày xóa ô đã chọn và tải lại. `BookingHistoryScreen` tải hồ sơ sau khung hình đầu và hiển thị được dòng đơn thiếu check-in. Checkout tiếp tục dùng báo giá và xác nhận hiện có. [Kế hoạch](../plans/rebook-court.md)

Đã kiểm đường đi từ tab Lịch sử vào lưới, giá theo bảng hiện tại, ô bận, ô thiếu giá, đổi ngày, sân con vắng, lỗi mạng và thử lại. Kiểm API qua Web với tài khoản demo lấy được đơn sân D1 và báo giá 120.000 đ cho một khung giờ mới. Bài kiểm dừng ở báo giá. Bản cuối qua 48 test Flutter và analyzer. Gateway phục vụ đúng Web build mới tại `127.0.0.1:5173`. APK x64 đã cài và mở thành công trên `emulator-5554`.

## 25/11/2026 · Bản đồ tương tác và Flutter Web

**Vị trí sân** trong `CourtDetailScreen` hiển thị tile vệ tinh VietMap. `InteractiveCourtMap` hỗ trợ kéo, chụm, zoom bằng cuộn chuột và nút, cùng nút về khu vực sân. Backend Java lấy tâm từ địa chỉ khớp hoặc tọa độ khu vực. Sân có dữ liệu khu vực hiển thị nhãn tham khảo. `CourtLocationPanel` giữ địa chỉ, chỉ đường Google Maps và ảnh tĩnh dự phòng. `CourtMapController` giới hạn ô theo zoom và phạm vi sân. [Kế hoạch](../plans/interactive-court-map.md)

Java và Flutter đã build, APK x64 đã cập nhật lên `emulator-5554`. Flutter kiểm kéo và chụm khi bản đồ nằm trong vùng cuộn, nút zoom, đặt lại tâm và màn hình thiếu tọa độ. Harness offline qua 14 Java, 79 Python và 4 chat eval. Tích hợp SQL dev cô lập qua tile VietMap ở zoom 13, 16, 19, hai ô liền kề và phần Xé vé, bạn bè, nhóm cộng đồng. Gateway Flutter Web ở `127.0.0.1:5173` trả HTML, JS, CanvasKit và tile qua Java cổng `8080`. Phiên công cụ mở trình duyệt báo lỗi kết nối. [Chạy lại bản web](flutter.md#xem-flutter-trên-web-ở-máy-dev)

## 25/11/2026 · Nhóm cộng đồng và Trang chủ

Đã triển khai [kế hoạch nhóm và Trang chủ](../plans/community-groups-home.md). Tab Cộng đồng mở Nhóm và Xé vé. Trong Nhóm có khám phá công khai, nhóm của tôi, tạo nhóm và lời mời riêng tư. Thành viên đọc và gửi chat, chủ nhóm quản lý thành viên, chuyển chủ và ẩn tin. Java kiểm quyền từ JWT, dùng transaction theo nhóm và hai cursor để phân trang lịch sử và đồng bộ thay đổi.

Trang chủ nối tìm sân, lối tắt, lịch sắp tới, sân, kèo còn chỗ và nhóm theo tài khoản. Ảnh `assets/images/background.jpg` phủ kín phần đầu Trang chủ phía sau logo, ô tìm sân và các lối tắt. Thẻ lịch và kèo mở thẳng chi tiết. Ảnh sân dùng fallback với các URL lỗi. Kiểm trực quan trên emulator đã xác nhận bố cục Trang chủ, thẻ nhóm công khai và mục Xé vé. Nhãn Nhóm/Xé vé dùng màu chữ của AppBar và số chỗ đọc được cạnh nút Trợ lý.

Migration `013_community_groups.sql` đã áp dụng trên `appDatSan`. Backend Java chạy cổng 8080. Dữ liệu demo có nhóm **Pickleball cuối tuần (Demo)** với hội thoại mẫu và lời mời **Nhóm luyện tập D1 (Demo)** dành cho Minh Anh. Bộ Flutter đạt 42 test và analyzer sạch. Harness đạt 14 test Java, 79 test Python, 4 chat eval. Kiểm tích hợp SQL Server qua quyền nhóm riêng, mời và thu hồi, gửi đồng thời, retry, ẩn tin và chuyển chủ.

## 25/11/2026 · Dữ liệu demo cho Cộng đồng và Bạn bè

Đã nạp trực tiếp vào DB `appDatSan` 5 tài khoản có nhãn Demo, một cặp đã kết bạn với 6 tin nhắn hai chiều, một lời mời đến và một lời mời đã gửi. Tài khoản chính là `minhanh@demo.datsan.test`. Thông tin đăng nhập dùng khi test nằm trong `.harness/social-demo/accounts.json` ngoài Git.

Sân Pickleball Demo có sân con D1 và 4 khung giờ mẫu. Ba kèo đã xuất bản vào 26–28/11/2026 để thử tham gia, xem kèo của mình và rời kèo đầy. Đơn của Minh Anh ngày 29/11/2026 lúc 18:30–19:30 dành cho thao tác mở kèo từ Lịch sử. Đã đối chiếu tài khoản, kèo, chỗ khách và hội thoại qua API rồi kiểm số bản ghi trên SQL Server.

## 25/11/2026 · Kết bạn và tin nhắn riêng

Đã hoàn thành chặng sau bản đồ và Xé vé. Trong Cộng đồng, người dùng tìm theo tên, gửi lời mời, chấp nhận, từ chối hoặc hủy lời mời đang chờ. Hai bạn bè truy cập hội thoại theo JWT. Tin nhắn văn bản tải theo cursor, làm mới trong hội thoại đang mở, và retry theo UUID của người gửi. SQL Server lưu một quan hệ cho mỗi cặp và một tin cho mỗi UUID của người gửi trong hội thoại.

Migration `012_friendship_messages.sql` đã áp dụng trên DB dev `appDatSan`. Kiểm tích hợp cô lập đã qua cả ba nhóm chức năng với VietMap, JWT và SQL Server. Ca social gồm tìm theo tên, người nhận chấp nhận, tài khoản thứ ba bị chặn, tin tiếng Việt và emoji hai chiều, gửi lại đồng thời, phân trang và thời gian UTC. Bản cuối bổ sung kiểm từ chối số chỗ lẻ và chạy lại toàn bộ tích hợp.

Offline đạt 14 test Java, 79 test Python và 4 chat eval. Flutter đạt 37 test, analyzer sạch và build APK debug cho Android x64. Backend Java dev đang chạy cổng 8080, ảnh sân hiện có trả PNG HTTP 200, API bạn bè thiếu JWT trả 401. Xem [kế hoạch, đường dẫn và cách chạy lại](../plans/court-map-community.md). Thao tác trực tiếp trên thiết bị vẫn là phần kiểm còn mở.

## 25/11/2026 · Bản đồ sân và Xé vé

Chi tiết sân hiển thị ảnh VietMap từ Java và có nút mở Google Maps bằng địa chỉ. Hai khóa được nạp ở backend, qua cấu hình cục bộ ngoài Git hoặc biến môi trường. Nếu tọa độ danh mục chỉ là tọa độ seed thì ảnh ghi khu vực tham khảo. Tiêu chí nghiệp vụ và luồng máy chủ nằm trong [kế hoạch](../plans/court-map-community.md).

Flutter mở kèo theo từng khung giờ từ Lịch sử. Tab Cộng đồng hiển thị kèo còn lịch, số chỗ, thao tác giữ/trả chỗ và đóng kèo. Migration `011_community_games.sql` đã áp dụng trên SQL Server dev. Kiểm trên DB cô lập qua phân quyền bằng JWT, tạo trùng, hai khách tranh chỗ cuối, trả chỗ, đóng và hết giờ. Ảnh VietMap 200 cả khi địa chỉ khớp và khi dùng khu vực tham khảo. Harness offline qua Java/Python/chat eval. Flutter qua 35 test và analyzer. Bắt đầu chặng kết bạn sau khi các cổng kiểm trên đạt.

## 24/11/2026 · Mic và phát voice trên Flutter

Đã thêm mic bên trái ô nhập trong **Trợ lý đặt sân**. Flutter ghi WAV tối đa 30 giây, gọi `/voice/chat` bằng JWT và gửi chung lịch sử với chat chữ. App hiển thị phiên âm và tự phát WAV khi có. Nút riêng trên thẻ đặt sân gửi mã xác nhận cho lượt ghi và kiểm phiên người dùng cùng mã khớp trước khi gọi luồng đặt sân hiện có. Android dùng API 23 trở lên.

Đã qua 31 test Flutter, gồm fixture cho mic, quyền, phát audio và xác nhận theo thẻ. Analyzer sạch. Đã build APK x64, cài cập nhật lên `emulator-5554` và thấy mic trên khung trợ lý đang mở. Backend nhận được các bản ghi từ emulator, còn những lượt quan sát trả 422 khi nhận dạng lời nói. Bước thử tiếp theo là bật **Enable Host Microphone Access** trong Android Emulator rồi chạy một lượt nói và nghe. [Hợp đồng voice](../voice.md)

## 24/11/2026 · Chat và voice dùng chung OpenRouter

AI service dùng `OPENROUTER_API_KEY` cho chat chữ, phiên âm và đọc câu trả lời. Chat mặc định gọi `openai/gpt-4.1-mini` qua OpenRouter. Voice gọi `openai/gpt-4o-mini-transcribe` và `openai/gpt-audio-mini` cho audio. Hai cách nhập cùng đi qua `run_chat` trong lượt hội thoại. Đã cập nhật `app/config.py`, `.env.example`, test và [tài liệu voice](../voice.md). Nguồn khóa cho voice lấy trực tiếp từ cùng cấu hình chat.

Đã khởi động lại AI service ở cổng 8000. `POST /chat` trả HTTP 200 với câu trả lời FAQ từ model thật và có nguồn Qdrant. Thử OpenRouter với câu tiếng Việt tổng hợp tạo WAV 177.644 byte và phiên âm thành “Xin chào, tôi muốn tìm sân pickleball.” Offline qua 79 test Python và 4 chat eval. Bước tích hợp còn lại là gọi voice bằng JWT từ app và kiểm trên thiết bị.

## 24/11/2026 · Dịch vụ đi kèm theo sân

Đã triển khai [dịch vụ đi kèm](../plans/court-services.md) trên Java và Flutter. Năm nhóm gồm đồ uống, đồ ăn, dụng cụ, tiện ích trả phí và combo. Menu công khai theo `clubId`. Flutter xem tại chi tiết sân, chọn số lượng trong `PaymentScreen` và xem bản ghi đã mua trong lịch sử. Nhánh proposal cũ tiếp tục gửi đơn chỉ có slot.

Java báo giá và tạo đơn theo cùng logic, từ danh mục đang bán tại sân. Lưu tên, số lượng, đơn giá dịch vụ và cập nhật tổng đơn trong cùng transaction. Checkout truyền `expectedTotalPrice` và thử lại bằng cùng key nếu mất kết nối. Giá đổi mở báo giá mới để khách xác nhận lại. MoMo đọc tiền từ đơn đã lưu. Lịch sử thêm `bookingId` để tải dịch vụ bằng JWT chủ đơn.

Migration `010_court_services.sql` đã áp dụng trên DB dev `appDatSan`. Đã kiểm 14 test Java, 78 test Python, 4 chat eval, 26 test Flutter và analyzer. Kiểm API SQL Server cô lập qua quyền, giá đổi, gửi song song, snapshot giá và số tiền 124.000 đ qua MoMo giả. Bước vận hành tiếp theo là nhập menu thực tế cho từng sân. Thanh toán trên thiết bị chưa được kiểm.

## 24/11/2026 · Đối chiếu FE với các tính năng mới

Đã kiểm bốn mục gần nhất trong [ngữ cảnh Flutter](flutter.md#trạng-thái-tích-hợp-khi-khảo-sát). Chat chữ đọc được câu trả lời của tools, còn thiếu vị trí GPS và metadata. Luồng Sân gần tôi gửi đúng tọa độ và hiển thị số Java trả về. Độ chính xác vẫn phụ thuộc điểm ghim sân và phép làm tròn đã ghi trong báo cáo khoảng cách. Voice mới có API phía AI.

Widget test xác nhận chi tiết đơn vẫn cho chấm khi `canReview: false` và lỗi khi `trangThaiCheckIn: null`. Request nửa sao do FE gửi sẽ bị Java từ chối. Đợt này xác nhận hiện trạng bằng 24 test Flutter có sẵn và 5 ca fixture, cùng suite Java, Python và chat eval. Bước FE tiếp theo là dùng `canReview`, xử lý check-in rỗng và giới hạn sao nguyên trước khi nối voice và vị trí trong chat.

## 24/11/2026 · Ngữ cảnh frontend Flutter

Đã đọc mã Flutter trong `app_dat_san_master/` và đối chiếu điểm nối Java, AI service. Thêm [ngữ cảnh frontend](flutter.md) và [skill Flutter](../../skills/datsan-flutter/SKILL.md). Cập nhật đường dẫn trong `AGENTS.md`, tài liệu kiến trúc và reference để phiên sau tìm FE ngay trong workspace. App có Git riêng.

FE đã có tìm sân gần từ Geolocator, đặt sân, MoMo, lịch sử, form đánh giá và trợ lý chữ với thẻ xác nhận. Các mục tích hợp cần theo dõi là cờ `canReview` và sao nguyên, vị trí thật trên thiết bị, `location` trong chat và mic/loa cho voice. Context ghi từng điểm vào mã và liên kết đến các hợp đồng đã có.

`flutter test --no-pub` qua 24 test, `flutter analyze --no-pub` không báo vấn đề. Chặng này cập nhật tài liệu và skill. Các luồng chạy trên thiết bị vẫn cần kiểm khi tích hợp.

## 24/11/2026 · Đánh giá sân sau thanh toán

Đã triển khai theo [kế hoạch và hợp đồng](../plans/paid-court-reviews.md). `POST /api/reviews` nhận 1–5 sao nguyên và lấy khách từ JWT. Cả tạo và sửa đều yêu cầu booking của khách tại sân có giao dịch `PAID`. Quyền mở ngay sau khi thanh toán xác nhận, kể cả đơn hẹn ngày sau. Mỗi khách một đánh giá cho mỗi sân. Khóa dòng khách trong transaction để hai lượt gửi đầu tiên cùng cập nhật một đánh giá. Giữ dữ liệu đánh giá cũ.

`GET /api/bookings/booked-user` thêm `canReview` theo từng đơn và trả một dòng cho mỗi slot. Thay đổi tập trung ở `ReviewServiceImpl`, `ReviewRequest`, query booking và DTO lịch sử. API đọc review và tổng hợp điểm tiếp tục lấy từ bảng `danhGia`. Nguồn thanh toán dùng schema migration 002.

Offline qua 9 test Java, 78 test Python và 4 ca hợp đồng chat. Maven đóng gói thành công. Kiểm API với SQL Server và dữ liệu cô lập đã qua điều kiện chủ đơn, trạng thái thanh toán, số sao, lịch sử, gửi song song và điểm trung bình. Bước tích hợp còn lại nằm ở Flutter, hiển thị nút theo cờ `canReview` và gọi API lưu.

## 24/11/2026 · Kiểm thử khoảng cách đến sân

Đã lập kế hoạch và chạy kiểm chứng chỉ đọc theo [kế hoạch và báo cáo](../plans/distance-accuracy.md). `evals/check_court_distances.py` chạy truy vấn gốc trên SQL Server với tọa độ kiểm thử rồi đối chiếu Haversine và migration 008. API Java vừa build cũng đã được gọi với tọa độ kiểm thử. 24/24 sân ở DB dev trùng tọa độ mẫu. Phép tính khớp với các tọa độ đang lưu trong độ làm tròn, lệch tối đa 4,66 m. Làm tròn trước lọc và sắp xếp khiến điểm 4 m thành 0 m, đảo thứ tự hai điểm gần và đưa sân khoảng 1.004 m vào bán kính 1 km. Vĩ độ NaN và bán kính Infinity trả HTTP 500.

Bộ offline qua 78 test Python và 4 ca hợp đồng chat. Java build thành công. Bài thử SQL trả mã 1 với 3 kiểm tra đạt và 4 kiểm tra chưa đạt. Chặng này thêm kế hoạch và bài kiểm thử, chưa triển khai các sửa đổi. Bước tiếp theo là xác minh điểm ghim từng sân, lọc và sắp xếp trước khi làm tròn, rồi nối và kiểm vị trí Flutter trên thiết bị thật.

## 24/11/2026 · Hội thoại bằng giọng nói

Đã thực hiện `docs/plans/voice.md`. API gồm `/voice/transcribe`, `/voice/chat` và `/voice/speech`. Các route kiểm JWT qua Java. Voice chat gọi cùng `run_chat` với chat chữ. Khi app gửi mã đề xuất đang chờ, Python đối chiếu cả câu xác nhận và trả quyết định kèm ID để app xử lý qua luồng Java hiện tại.

OpenRouter đã được kiểm thật ở cả hai chiều, với `openai/gpt-audio-mini` tạo WAV và `openai/gpt-4o-mini-transcribe` phiên âm thành “Xin chào, tôi muốn tìm sân Pickleball.” Endpoint speech chuyên dụng cũ trả 400. Luồng tạo giọng đối chiếu transcript và bỏ audio nếu nội dung không khớp. Thay đổi tập trung trong `ai-service/app/voice/`, `app/api/voice.py`, `app/api/chat_models.py`, cấu hình AI và test voice. Hợp đồng ở `docs/voice.md`.

`./evals/run.cmd --scope ai` đã qua 78 test Python và 4 ca hợp đồng chat. Kiểm thử API và xác nhận dùng fixture, còn bài thử OpenRouter dùng tiếng Việt tổng hợp. Java giữ nguyên theo fingerprint. Bước tiếp theo là nối mic, loa và trạng thái proposal trong source Flutter, sau đó kiểm một phiên trên thiết bị thật.

## 23/11/2026 · Công cụ tra cứu của trợ lý

Đã triển khai kế hoạch `docs/plans/agent-tools.md`. Graph chọn nhánh tools khi người dùng cần tìm sân, xem bảng giá, đọc đánh giá, kiểm tra lịch trống hoặc xem lịch đặt cá nhân. Model trích một tool theo schema. Python đọc API Java và dựng câu trả lời. `/chat` giữ nhãn công khai `advisory` cho lượt tra cứu và thêm metadata `tool`. Request có thể truyền `location` để tìm theo khoảng cách.

Thay đổi tập trung tại `ai-service/app/tools/`, `app/graph/`, `app/api/main.py` và `app/clients/booking_api.py`. Java tiếp tục xác thực qua JWT và xử lý tạo đơn ở luồng xác nhận hiện hành. Sơ đồ, hướng dẫn và skill AI đã cập nhật theo `docs/agent-tools.md`.

`./evals/run.cmd --scope ai` đã qua 61 test Python, gồm 16 ca mới của nhánh tool, và 4 ca hợp đồng chat. Kiểm chứng dùng fixture. Chưa kiểm routing bằng model thật hoặc triển khai Flutter. Khi tích hợp vị trí, gửi `location` từ client cùng lượt tra cứu.

## 23/11/2026 · Harness phát triển Codex

Mục tiêu là tự động chạy plan → implement → verify → review cho từng yêu cầu. Dùng `docs/templates/task.md` để mô tả yêu cầu và `harness/run.cmd` để chạy. Repo có `docs/spec.md`, `docs/architecture.md`, `docs/decisions.md` và `docs/harness.md`.

Đã cài năm skill workflow trong `.agents/skills/` và Stop hook tùy chọn trong `.codex/hooks.json`. Cấu hình phiên riêng ở `.codex/config.toml` dùng `approval_policy = "never"` và `sandbox_mode = "workspace-write"`. Runner dùng phiên chỉ đọc cho plan/review và phiên workspace-write cho bước sửa. Mỗi lượt lưu log và diff theo mốc đầu task trong `.harness/runs/`. `.harness/latest.json` trỏ tới báo cáo gần nhất.

Kiểm chứng có 45 test Python, 4 ca hợp đồng chat, 2 test vòng feedback và Maven biên dịch Java bằng dependency cache. Suite Java offline hiện thực thi 0 test vì test Spring context cần hạ tầng thật. Bài thử Codex CLI thật đã hoàn tất cả bốn bước với nhiệm vụ kiểm chứng chỉ đọc. Lỗi kiểm chứng và finding review được thử bằng fixture riêng. Hook được chạy trực tiếp với input mẫu.

Bước tiếp theo là cung cấp một yêu cầu tính năng có tiêu chí nghiệm thu. Tham chiếu `docs/harness.md` để biết cách đọc kết quả và phần tích hợp cần kiểm thêm theo nhiệm vụ.

## Snapshot kiến trúc 13/11/2026

Cập nhật 13/11/2026. Đây là trạng thái của lần khảo sát; yêu cầu mới của người dùng có thể mở phạm vi triển khai mới.

## Mục tiêu đã được yêu cầu

Đọc backend và ai-service, vẽ lại orchestrator, tạo skill lưu ngữ cảnh; chưa code ứng dụng.

## Đã xác minh từ source

- `demo/`: Spring Boot / SQL Server; `ai-service/`: FastAPI / LangGraph / Qdrant.
- Graph một router, một trong ba nhánh FAQ/advisory/booking mỗi lượt, không có memory server hay loop tool-calling.
- AI gọi Java để đọc lịch/giá và quote; không tạo booking. Flutter được mô tả trong tài liệu nhưng không có source trong workspace.
- Java lấy danh tính khách từ JWT và tính lại giá khi lưu booking; payment dùng số tiền từ booking đã lưu.
- Chống trùng request bằng key không chứng minh chống trùng slot. Xem B1–B5 trong `known-gaps.md`.
- Đã ghi các khác biệt RAG/backend, JWT chủ sân và notification trong `known-gaps.md`.

## Tài liệu cần mở lại

1. `AGENTS.md` và `skills/datsan-system-context/SKILL.md`.
2. `docs/architecture/orchestrator.md` khi cần tổng quan.
3. `docs/context/feature-map.md`, rồi skill/reference đúng miền.
4. `docs/context/known-gaps.md` cho những điều chưa thể coi là bảo đảm.

`source-inventory.json` ghi fingerprint của 171 file source/config/data tại thời điểm khảo sát. Nếu source đổi, đọc lại file và cập nhật ngữ cảnh; không coi snapshot là source of truth vĩnh viễn.

## Kiểm chứng đã chạy

Trong `ai-service/`, dùng interpreter `.venv` sẵn có:

```powershell
.venv\Scripts\python.exe -B -X utf8 -m pytest tests -q -p no:cacheprovider
```

Kết quả: **45 passed**. Không gọi model/gateway/DB/Qdrant thật, không khởi động backend, không chạy SQL migration hoặc ingest. Chưa có kết luận end-to-end với Flutter.

## Thay đổi trong lần khảo sát

Chỉ thêm hướng dẫn, tài liệu và gói skill. Working tree đã có nhiều sửa/xóa/thêm source trước khi khảo sát; đó là thay đổi sẵn có của người dùng. Không hoàn tác hoặc ghi đè chúng.

Đã kiểm tra 7 skill bằng validator của skill-creator, kiểm liên kết Markdown và so fingerprint 171 file source với trước khi tạo tài liệu: không file source nào thay đổi. Có 6 nguồn Mermaid và 7 gói ZIP mang đuôi `.skill`; tra `docs/context/skills-guide.md` để chọn gói.

## Cách ghi tiếp khi bắt đầu một tính năng

Thay phần dưới bằng thông tin thật của nhiệm vụ đang làm; không ghi token/secret. Không cần ghi nhật ký từng lệnh.

- Mục tiêu hiện tại và phạm vi đã được yêu cầu.
- Đường đi request → service/node → repository/API → response.
- Hợp đồng phải giữ và quyết định mới kèm lý do.
- File đã đổi, thay đổi nào tồn tại từ trước.
- Kiểm chứng đã chạy, kết quả và phần chưa được kiểm.
- Việc còn lại, điều chưa rõ và bước tiếp theo cụ thể.

Hiện chưa có nhiệm vụ triển khai ứng dụng đang dở. Chờ yêu cầu tính năng tiếp theo; không tự chọn sửa toàn bộ known-gaps.
