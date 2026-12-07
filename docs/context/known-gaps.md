# Giới hạn và chỗ cần kiểm chứng

Đây là kết quả đọc source ngày 13/11/2026, **không phải danh sách công việc đã được cho phép triển khai**. Phân biệt bằng chứng có trong source và trạng thái hạ tầng chưa quan sát. Mọi đường dẫn tính từ gốc repo.

## Luồng đặt sân

| ID | Quan sát và hệ quả | Điểm kiểm chứng |
|---|---|---|
| B1 | Luồng tạo đơn lẻ và đặt hằng tuần khóa cùng dòng cơ sở và kiểm tra giao lịch trong giao dịch. Báo giá phản ánh lịch tại thời điểm đọc. | `BookingSchedule`, `RecurringBookingService`, `BookingServiceImpl` |
| B2 | Đơn lẻ giữ cấu trúc idempotency cũ. Chuỗi yêu cầu khóa idempotency, lưu dấu vân tay nội dung và biên nhận trong giao dịch tạo các đơn. | `findByIdempotencyKey()`, migration 003 và 014 |
| B3 | Quote chọn band theo timeStart, cộng nguyên giá cho mỗi detail và tính giờ bằng `Math.round(n*30/60f)`. Chưa kiểm timeEnd > start, độ dài 30 phút, slot lặp, quá khứ hay giờ mở cửa ở backend. | `PricingServiceImpl.findBand/quote`, `BookingRequest`, `BookingDetailRequest` |
| B4 | Booked-fields lấy tất cả detail của club, chưa lọc trạng thái thanh toán/giải phóng slot; chưa thấy hủy đơn hay hold có TTL. | `findReservedSlotsByClub()`, `Booking`, `PaymentServiceImpl` |
| B5 | Tạo đơn tính lại giá. Checkout Flutter và xác nhận proposal hiện gửi `expectedTotalPrice` để báo 409 nếu giá đổi. Client cũ gửi thiếu trường này có thể nhận giá mới khi ghi. | Java pricing và create; proposal chưa có version/expiry |

## AI và RAG

| ID | Quan sát và hệ quả | Điểm kiểm chứng |
|---|---|---|
| A1 | Proposal hiển thị giờ trống tại thời điểm tra cứu. Lịch có thể thay đổi giữa lúc xem đề xuất và lúc xác nhận. | `graph/nodes.py: make_booking`, `clients/booking_api.py` |
| A2 | Resolve club lấy top-1 không ngưỡng/đo độ mơ hồ; có hit không đồng nghĩa đúng sân. | `_resolve_club()` |
| A3 | Ngày “mai/thứ bảy” do LLM trích; planner chỉ validate ngày đã trích. Đồng hồ API và planner là datetime naive. | `EXTRACT_BOOKING`, `make_booking`, `planner.py`, `api/main.py` |
| A4 | History do client gửi, chỉ dùng phần cuối 4/6 turn; chưa có session store/checkpointer. API cho 20 turn nhưng không dùng tất cả. | `ChatRequest`, `_history_messages`, `build_agent()` |
| A5 | Lỗi Qdrant/embedding chưa có recovery trong node. Healthz không probe dependency. Parse JSON ngoài fallback nên JSON lỗi không tự gọi secondary. | `nodes.py`, `llm/factory.py`, `api/main.py` |
| R1 | `_price_sentences()` ghi `đ/giờ`, còn Java tính nguyên price cho từng slot 30 phút. Cùng số trong DB nhưng khác đơn vị diễn giải; không kết luận đơn vị kinh doanh đúng nếu chưa xác nhận. | `ingest/sources.py`, `PricingServiceImpl` |
| R2 | API danh sách sân tính review động; ingest đọc `san.rating` tĩnh. AI cũng chưa ingest tọa độ; `/chat` không có lat/lng, nên “gần nhất” chưa có phép tính khoảng cách như API sân gần tôi. | `SanServiceImpl`, `_SAN_SQL`, `ChatRequest` |
| R3 | API sân lọc tên; ingest còn lọc status=1. Chỉ mục cập nhật thủ công, nên đổi sân/giá/rating không tự đến AI. | `SanRepository`, `sources.py`, `run_ingest.py` |
| R4 | Báo cáo retrieval dựa 41 câu và 4 hồ sơ sân thời điểm cũ. Recall@5=1.00 không chứng minh chất lượng với 24 sân hoặc trả lời cuối. | `eval/REPORT.md`, `questions.yaml`; dữ liệu live chưa kiểm |
| R5 | FAQ mô tả chống trùng slot, sửa hồ sơ/đổi mật khẩu và một số UI chưa có endpoint tương ứng trong repo này. RAG có thể trả lời đúng ngữ liệu nhưng lệch backend. | `data/faq.yaml` đối chiếu controller hiện có |

## Quyền, thanh toán và notification

| ID | Quan sát và hệ quả | Điểm kiểm chứng |
|---|---|---|
| S1 | JWT chủ sân HS512/secret riêng; filter chung chỉ xác minh JWT khách và load bảng users. Chưa thấy adapter nối hai luồng. | `ChuSanJwtUtil`, `JwtAuthenticationFilter`, `UserDetailsServiceImpl` |
| S2 | `/api/fcm/**` và `/api/users/**` trừ profile mở public. Update FCM lấy ID từ body/path, chưa kiểm chủ ID. API đọc chủ sân yêu cầu filter chung nhưng chưa kiểm quyền đối tượng. | `SecurityConfig`, các controller FCM/User/ChuSan |
| S3 | AI không có hàm ghi, nhưng dùng JWT thông thường; tài khoản ingest trong ví dụ là sa. Chưa có bằng chứng giới hạn read-only bằng scope/quyền hạ tầng. | `BookingApiClient`, `config.py`, `.env.example` |
| S4 | Có secret/cấu hình service-account trong workspace; chỉ ghi vị trí sử dụng, không sao chép giá trị. Generic error handler còn trả exception message. | `application.properties`, `FirebaseConfig`, `ChuSanJwtUtil`, `GlobalExceptionHandler` |
| P1 | Giao dịch cũ có thể chứa nhiều QR đang chờ do được tạo trước khi khóa theo booking. Java ưu tiên PAID rồi PENDING và dùng lại giao dịch phù hợp. | `PaymentServiceImpl`, `PaymentTransaction`, migration 002 |
| P2 | IPN kiểm HMAC, partnerCode, orderId và amount. Controller vẫn trả 204 khi handler trả false. Body sai schema có thể bị framework từ chối. | `handleIpn()`, `PaymentController.handleMomoIpn()` |
| P3 | Cấu hình source dùng gateway test, URL IPN example; chưa xác minh IPN thực tế hoạt động. Check-status pending có thể gọi gateway mỗi lần poll, chưa throttle. | `application.properties`, `queryMomoAndUpdate()` |
| N1 | Listener là @EventListener đồng bộ trước commit; chưa có outbox/after-commit/retry. Catch lỗi gửi không tự đảm bảo transaction DB luôn commit nếu đã bị đánh dấu rollback-only. | Hai listener + `NotificationServiceImpl` |
| N2 | NotificationController bị comment. Booking listener chỉ thông báo khách; service push chủ sân chưa có caller trong luồng booking. | `NotificationController`, `BookingNotificationListener`, `ChuSanNotificationServiceImpl` |

## Tài liệu cũ cần đọc có đối chiếu

- Mermaid thông báo cũ vẽ ghi `chu_san_notifications` từ booking, nhưng source chính chưa có bước đó.
- Sơ đồ cũ vẽ booking–payment một-một; migration/entity hiện cho nhiều transaction theo booking_id.
- Sơ đồ đăng ký khách cũ có kiểm phone; `UserServiceImpl.register()` hiện chỉ kiểm email. Chủ sân có kiểm cả email/phone.
- Sơ đồ khoảng cách gọi Haversine; native query hiện dùng spherical law of cosines có clamp ACOS.
- Báo cáo ngày 28/10/2026 có số lượng DB ở thời điểm đó; không dùng như số liệu live ngày khảo sát này.

Những vấn đề này đã được ghi lại, chưa sửa trong lần đọc dự án. Chỉ chọn giải pháp sau khi có yêu cầu tính năng và kiểm chứng đúng nguồn cần thiết.
