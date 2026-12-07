# Bản đồ tính năng và điểm vào mã nguồn

Snapshot 13/11/2026. Đường dẫn Java rút gọn dưới đây tính từ `demo/src/main/java/com/example/demo/`; đường dẫn Python tính từ `ai-service/`. Đọc [kiến trúc](../architecture/orchestrator.md) trước khi đổi luồng liên service.

Xem màn hình, provider, repository và mức tích hợp Flutter tại [ngữ cảnh frontend](flutter.md).

## API đang được khai báo

Quyền dưới đây lấy từ `SecurityConfig` và controller hiện tại, không phải mô hình quyền mong muốn. `JWT khách` nghĩa là filter chung chỉ xử lý JWT khách hàng. API chủ sân chưa được nối với cơ chế xác thực riêng trong filter.

| Method và đường dẫn | Quyền hiện tại | Controller / xử lý |
|---|---|---|
| `GET /healthz` trên AI | Không có xác thực trong FastAPI | `app/api/main.py`; trạng thái cấu hình, chưa probe dependency |
| `POST /chat` trên AI | Header Authorization tùy chọn. Quote và lịch cá nhân cần token hợp lệ | `app/api/main.py` → `graph/build.py` → `graph/nodes.py`, gồm [5 tool tra cứu](../agent-tools.md) |
| `POST /voice/transcribe`, `POST /voice/chat`, `POST /voice/speech` trên AI | JWT khách được Java xác thực | `app/api/voice.py` → OpenRouter, orchestrator và quy tắc xác nhận giọng nói. [Hợp đồng voice](../voice.md) |
| `POST /api/auth/login` | Public | `AuthController` → `AuthServiceImpl` → AuthenticationManager → JWT |
| `POST /api/user/register` | Public | `UserAccountController` → `UserServiceImpl`; BCrypt, kiểm email |
| `POST /api/user/logout` | Public | `UserAccountController`; chỉ trả lời để client xóa token |
| `GET /api/users` | Public | `UserController` → `UserServiceImpl` → native `SELECT *` |
| `GET /api/users/profile` | JWT khách | `ProfileController`; principal → email → user, dựng đối tượng public |
| `PUT /api/users/{id}/fcm-token` | Public theo matcher `/api/users/**` | `UserController` → `UserServiceImpl`; ID lấy từ path |
| `POST /api/chu-san/login` | Public | `ChuSanController` → `ChuSanServiceImpl` → `ChuSanJwtUtil` |
| `POST /api/chu-san/register` | Public | `ChuSanServiceImpl`; kiểm email/phone, BCrypt |
| `GET /api/chu-san/me/{id}` | Filter chung yêu cầu xác thực | `ChuSanController`; ID lấy từ path, chưa kiểm chủ ID |
| `GET /api/chu-san/all` | Filter chung yêu cầu xác thực | `ChuSanController` → `findAll()` |
| `POST /api/fcm/save-token` | Public | `ChuSanFcmController` → `ChuSanFcmTokenServiceImpl` |
| `GET /api/sans?lat=&lng=&banKinhKm=` | Public | `SanController` → `SanServiceImpl` → `SanRepository`, `ReviewRepository` |
| `GET /api/sans/{clubId}/services` | Public | `CourtAddonController` → mục dịch vụ đang bán tại sân |
| `GET /api/sans/{clubId}/map` | Public | `CourtMapController` → tâm bản đồ và cờ `approximate`. Trả 204 nếu thiếu dữ liệu, 404 nếu sân không tồn tại |
| `GET /api/sans/{clubId}/map/tiles/{z}/{x}/{y}` | Public | Tile đường phố hoặc vệ tinh VietMap qua Java. Tham số `layer` nhận `street` và `satellite`. Mặc định là vệ tinh. Phạm vi quanh sân, zoom 11–19 |
| `GET /api/sans/map/tiles/{z}/{x}/{y}` | Public | Tile đường phố cho bản đồ danh mục, zoom 5–19 và giới hạn vùng nhìn quanh Việt Nam |
| `GET /api/sans/{clubId}/map.png` | Public | `CourtMapController` → PNG từ VietMap, 204 khi thiếu dữ liệu hoặc ảnh |
| `GET /api/community/games?mine=&page=` | JWT khách | Kèo sắp diễn ra, trạng thái và số chỗ từ SQL Server |
| `GET /api/community/games?available=true`, `GET /api/community/games/{gameId}` | JWT khách | Lọc kèo còn chỗ cho Trang chủ và đọc trạng thái hiện tại khi mở thẻ |
| `GET, POST /api/community/groups` | JWT khách | Khám phá nhóm công khai, lấy nhóm của tôi hoặc lời mời qua `scope`. Tạo nhóm và thành viên chủ nhóm trong một transaction |
| `GET /api/community/groups/{groupId}`, `PUT, DELETE /api/community/groups/{groupId}/membership` | JWT khách, quyền theo nhóm | Xem thẻ, tham gia nhóm công khai hoặc rời nhóm |
| `GET /api/community/groups/{groupId}/members`, `PUT, DELETE /api/community/groups/{groupId}/invitation` | Thành viên hoặc người nhận lời mời | Danh sách thành viên, nhận hoặc từ chối lời mời đích danh |
| `PUT, DELETE /api/community/groups/{groupId}/members/{targetId}/invitation`, `DELETE /api/community/groups/{groupId}/members/{targetId}`, `PUT /api/community/groups/{groupId}/owner/{targetId}` | Chủ nhóm | Mời từ danh sách bạn bè, thu hồi lời mời hoặc thành viên, chuyển chủ |
| `GET, POST /api/community/groups/{groupId}/messages`, `PUT /api/community/groups/{groupId}/messages/{messageId}/hidden` | Thành viên đọc/gửi, chủ nhóm ẩn tin | Lịch sử theo ID. Thay đổi theo cursor phiên bản nhóm. UUID chống ghi tin trùng |
| `GET, POST /api/community/booking-slots/{slotId}/game` | JWT người đặt slot | Đọc hoặc mở một kèo cho khung giờ trong đơn |
| `PUT, DELETE /api/community/games/{gameId}/membership` | JWT khách | Giữ hoặc trả một chỗ. Server kiểm sức chứa trong transaction |
| `PUT /api/community/games/{gameId}/close` | JWT chủ kèo | Đóng nhận khách |
| `GET /api/social/people?q=&page=`, `GET /api/social/friends?state=&page=` | JWT khách | Tìm tên hiển thị, xem bạn bè và lời mời, không trả thông tin liên hệ |
| `PUT, DELETE /api/social/friends/{peerId}/request` và `PUT /api/social/friends/{peerId}/accept` | JWT khách | Gửi, hủy, từ chối hoặc chấp nhận lời mời. Chỉ người nhận chấp nhận được |
| `GET, POST /api/social/friends/{peerId}/messages` | Hai thành viên đã kết bạn | Đọc lịch sử theo cursor, gửi theo UUID chống ghi trùng |
| `GET /api/fields/{fieldId}/prices` | Public | `FieldController` → `FieldServiceImpl`; `fieldId` ở path thực chất là club/san ID |
| `GET /api/bookings/booked-fields?clubId=` | Public | `BookingController` → `BookingDetailServiceImpl` → query lịch bận |
| `POST /api/bookings/quote` | JWT khách | `BookingController` → `PricingServiceImpl`; không lưu booking |
| `POST /api/bookings` | JWT khách | `BookingController` → `BookingServiceImpl`; key tùy chọn, tính lại giá |
| `GET /api/bookings/booked-user` | JWT khách | Lịch sử của người gọi. `canReview` cho biết đơn của dòng lịch sử đã thanh toán thành công |
| `GET /api/bookings/{bookingId}/services` | JWT chủ đơn | Tên, số lượng và đơn giá dịch vụ đã lưu tại lúc tạo đơn |
| `GET /api/reviews/{sanId}` | Public | `ReviewController` → `ReviewServiceImpl` → constructor JPQL |
| `POST /api/reviews` | JWT khách | Tạo hoặc cập nhật 1–5 sao nếu khách có đơn `PAID` tại sân. [Hợp đồng](../plans/paid-court-reviews.md) |
| `POST /api/payment/create-momo?bookingId=&amount=` | JWT khách, kiểm chủ booking | `PaymentController` → `PaymentServiceImpl`; amount chỉ để log lệch |
| `GET /api/payment/check-status?orderId=` | JWT khách, kiểm chủ trước query gateway | `PaymentController` → `PaymentServiceImpl` |
| `POST /api/payment/momo-ipn` | Public, xác thực HMAC trong service | `PaymentController` → `PaymentServiceImpl` |

`NotificationController` không khai báo route hoạt động vì cả class bị comment. Chưa thấy endpoint đổi giá, dashboard/doanh thu chủ sân, check-in, xác nhận/hủy đơn, sửa hồ sơ hay reset mật khẩu trong source chính.

## Đọc theo miền

| Miền | File cần đọc cùng nhau | Reference chi tiết |
|---|---|---|
| AI orchestration | `app/api/main.py`, `app/graph/{build,state,nodes,prompts}.py`, `app/llm/*`, `tests/test_graph.py` | [AI](../../skills/datsan-ai-orchestrator/references/context.md) |
| RAG / ingest | `app/{embeddings,textnorm,retrieval,vectorstore}.py`, `app/ingest/*`, `data/faq.yaml`, `eval/*` | [RAG](../../skills/datsan-rag-knowledge/references/context.md) |
| Booking / pricing / history | `controller/BookingController`, `service/{BookingServiceImpl,PricingServiceImpl,BookingDetailServiceImpl}`, DTO Booking, 3 repository Booking và Field | [Booking](../../skills/datsan-booking-pricing/references/context.md) |
| Tài khoản / quyền | 5 controller Auth/User/UserAccount/Profile/ChuSan, 3 service Auth/User/ChuSan, `security/*` | [Auth](../../skills/datsan-auth-accounts/references/context.md) |
| MoMo / notification | `PaymentController`, `PaymentServiceImpl`, `MomoSignatureUtil`, `MomoFeignClient`, `event/*`, service Notification/FCM | [Payment / FCM](../../skills/datsan-payments-notifications/references/context.md) |
| Sân / khoảng cách / đánh giá | controller San/Field/Review, service San/Field/Review, repository San/Field/Review, entity San/Review | [Catalog / review](../../skills/datsan-catalog-reviews/references/context.md) |

Tên trong bảng Java bỏ đuôi `.java`. Interface nằm trong `service/iservice/`; không tìm các service tên cũ đã bị xóa trong Git hoặc checkout `.claude/worktrees/`.

## Cấu hình và lớp dùng chung

| File / nhóm | Điều cần biết |
|---|---|
| `demo/pom.xml` | Spring Boot 3.2.2; Java target 21; Spring Cloud 2023.0.3; Lombok 1.18.38; SQL Server, JPA, Security, OpenFeign, Firebase |
| `DemoApplication.java` | Điểm khởi động Spring Boot |
| `config/datasource/DataSourceConfig.java` | HikariCP, primary datasource, quét repository; một DB, transaction manager do Boot cấu hình |
| `application.properties` | Cổng 8080, SQL Server appDatSan, `ddl-auto=none`, giữ nguyên tên bảng/cột, password migration false; có cấu hình nhạy cảm, không sao chép giá trị |
| `config/FirebaseConfig.java` | Chỉ load `serviceAccountKey.json`; không thấy code dùng file JSON Firebase còn lại |
| `config/FeignConfig.java`, `MomoProperties.java` | Quét `service.feign`; MoMo qua nhóm `momo.*` |
| `config/WebMvcConfig.java` | CORS toàn cục chưa bật; annotation CORS nằm ở San/Field |
| `common/ApiResponse.java`, `Constants.java`, `PaymentStatus.java` | Envelope dùng một số route; type FCM; enum transaction |
| `exception/*` | `BusinessException` mang ErrorCode; GlobalExceptionHandler map HTTP; generic handler vẫn đưa message exception ra response |
| `utils/NativeQueryUtils.java` | Map `Object[]` nullable và numeric JDBC; đọc cùng query để giữ thứ tự cột |
| `utils/DateUtils.java`, `StringUtils.java` | Date `yyyy-MM-dd`, time `HH:mm:ss`; helper chuỗi |
| `ai-service/app/config.py`, `.env.example` | Settings frozen, đọc `.env`; ví dụ không phải bằng chứng cấu hình runtime |
| `ai-service/requirements.txt` | Dependency Python đã pin; dùng `.venv` sẵn có để kiểm tra |
| `ai-service/docker-compose.yml` | Chỉ chạy Qdrant, không triển khai Java hoặc Python API |

## SQL migration thủ công

| File | Mục đích và phụ thuộc |
|---|---|
| `001_widen_matkhau_for_bcrypt.sql` | Nới `users.matKhau` lên NVARCHAR(255) |
| `002_create_payment_transaction.sql` | Bảng transaction, unique momo_order_id, index booking_id |
| `003_create_booking_idempotency.sql` | PK idempotency_key, booking_id và user_id |
| `004_seed_price_club3.sql` | Thêm sanField club 3, copy bảng giá từ club 1 |
| `005_seed_20_san.sql` | Seed sân + sân con + giá; chỉ có dòng san chưa đủ để đặt |
| `006_seed_chu_san.sql` | Seed chủ sân demo và phân công sân; đọc sau 005 |
| `007_add_toa_do_san.sql` | Cột tọa độ nullable |
| `008_seed_toa_do_san.sql` | Tọa độ demo gần đúng, dùng sau 007 |
| `009_danhgia_unique.sql` | Xóa review trùng giữ id lớn nhất, tạo filtered unique index; có thay đổi dữ liệu |
| `010_court_services.sql` | Thêm danh mục `court_addon` và chi tiết dịch vụ `booking_addon` |

Không tự chạy SQL, ingest hoặc gọi gateway khi nhiệm vụ chỉ là đọc/nghiên cứu. Source không cho biết các migration nào đã chạy thật.

## Kiểm chứng phù hợp

Trong `ai-service/`: `.venv\Scripts\python.exe -B -m pytest tests -q -p no:cacheprovider` dùng fake, không gọi mạng. Snapshot khảo sát: 45 passed. `scripts/check_llm.py` gọi provider thật; `scripts/smoke_chat.py` gọi API và chỉ in cho người đọc, không có chấm điểm chất lượng tự động. `eval/run_eval.py` đo retrieval, không đo LLM; `--ingest` sẽ thay collection.

Backend hiện chỉ có `DemoApplicationTests.contextLoads`, phụ thuộc DB/Firebase khi boot. Chưa có suite unit test cho booking/pricing/payment/security; không xem contextLoads là bằng chứng các ràng buộc đồng thời hoạt động. Khi cần biên dịch hoặc test Java, kiểm tra JDK và dependency cache trước, không tự bật password migration để chữa lỗi test.
