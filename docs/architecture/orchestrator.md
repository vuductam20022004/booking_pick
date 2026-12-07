# Kiến trúc orchestrator — Đặt sân Pickleball

Đối chiếu ban đầu ngày **13/11/2026**. Ngày **23/11/2026** cập nhật sơ đồ AI và hợp đồng `/chat` sau khi thêm tool.

## Phạm vi và cách đọc

Nguồn chính là `demo/` và `ai-service/` cùng SQL, cấu hình và dữ liệu FAQ/eval. Danh mục 171 file, số dòng và SHA-256 của lần khảo sát đầu nằm ở [source-inventory.json](../context/source-inventory.json).

Flutter đã có trong `app_dat_san_master/`. Xem trạng thái tích hợp từ mã app tại [ngữ cảnh frontend](../context/flutter.md). `.claude/worktrees/` chứa checkout riêng. Inventory của lần khảo sát đầu tập trung vào Java và Python, bỏ qua dependency, cache, file biên dịch và khóa dịch vụ.

**Orchestrator AI là `build_agent()` của LangGraph.** Backend Java điều phối nghiệp vụ qua controller/service và Spring event. Hiện không có một workflow engine chung điều khiển cả chat → tạo đơn → thanh toán.

## 1. Toàn hệ thống

```mermaid
flowchart TB
    APP["App Flutter<br/>app_dat_san_master/"]
    subgraph AI["AI service · Python / FastAPI · cổng 8000 theo README"]
        CHAT["POST /chat<br/>message + history + Authorization + location tùy chọn"]
        GRAPH["LangGraph orchestrator<br/>router → một nhánh → END"]
        READ["BookingApiClient<br/>Tra cứu sân, giá, đánh giá, lịch và quote"]
        CHAT --> GRAPH --> READ
    end
    subgraph JAVA["Backend · Spring Boot 3.2.2 / Java 21 · cổng 8080"]
        SEC["Spring Security / JWT"]
        API["REST Controllers"]
        SVC["Booking · Pricing · Payment<br/>User · ChuSan · San · Review"]
        EVT["Spring ApplicationEventPublisher<br/>Listener đồng bộ"]
        SEC --> API --> SVC --> EVT
    end
    SQL[("SQL Server · appDatSan")]
    Q[("Qdrant · 6333 REST / 6334 gRPC")]
    LLM["LLM tương thích OpenAI<br/>Qwen / OpenRouter / Gemini / Fake"]
    ING["CLI ingest<br/>FAQ YAML + hồ sơ sân + bảng giá"]
    MOMO["MoMo gateway"]
    FCM["Firebase Cloud Messaging"]
    APP -->|"Chat"| CHAT
    CHAT -->|"answer, intent, proposal, sources và tool nếu có"| APP
    APP -->|"REST; xác nhận rồi tạo booking"| SEC
    READ -->|"API đọc · quote và lịch cá nhân cần Bearer"| SEC
    GRAPH -->|"Truy hồi"| Q
    GRAPH -->|"Phân loại, trích xuất, sinh câu trả lời"| LLM
    SVC -->|"JPA / native SQL"| SQL
    ING -->|"Đọc hồ sơ từ SQL bằng ODBC"| SQL
    ING -->|"Embedding rồi recreate / upsert"| Q
    SVC -->|"Feign create / query"| MOMO
    MOMO -->|"IPN public, kiểm HMAC trong service"| API
    EVT -->|"Lưu notification"| SQL
    EVT -->|"Push cho khách hàng"| FCM
```

`BookingApiClient` không có phương thức tạo đơn hay thanh toán. Đây là giới hạn của đường mã hiện tại; token chuyển tiếp vẫn là JWT thông thường của người dùng, chưa phải token có scope chỉ đọc. Ingest cũng chỉ thực hiện SELECT trong mã, chưa chứng minh tài khoản DB được giới hạn quyền đọc.

Backend không gọi ngược sang AI. Spring event chạy trong cùng tiến trình Java, chưa có queue, broker, outbox hoặc worker riêng.

Nguồn: [API AI](../../ai-service/app/api/main.py), [graph](../../ai-service/app/graph/build.py), [client Java](../../ai-service/app/clients/booking_api.py), [SecurityConfig](../../demo/src/main/java/com/example/demo/security/SecurityConfig.java), [FeignConfig](../../demo/src/main/java/com/example/demo/config/FeignConfig.java).

## 2. Bên trong orchestrator AI

```mermaid
flowchart TD
    START([START]) --> R["router<br/>LLM → JSON intent<br/>Lỗi LLM / JSON / nhãn lạ → faq"]
    R -->|"faq"| F["faq<br/>Qdrant faq top-5<br/>LLM trả lời theo ngữ liệu"]
    R -->|"advisory"| A["advisory<br/>Qdrant san_profile top-5<br/>LLM tư vấn / so sánh"]
    R -->|"tools"| T["LLM chọn công cụ và tham số<br/>Python kiểm schema"]
    T --> G["GET Java · sân, giá, đánh giá, lịch trống, lịch cá nhân"]
    G --> QTEXT["Python dựng answer và metadata tool"]
    R -->|"booking"| B["booking<br/>Tìm tối đa 4 hồ sơ làm gợi ý<br/>LLM trích club, date, time, duration"]
    B --> M{"Đủ trường bắt buộc?"}
    M -->|"Chưa"| ASK["Hỏi bù trường thiếu<br/>proposal = null"]
    M -->|"Đủ"| RES["Resolve club: tìm top-1<br/>Không có ngưỡng score"]
    RES --> PLAN["Python planner<br/>Cắt slot, kiểm giờ mở cửa / quá khứ"]
    PLAN --> LIVE["GET prices + GET booked-fields<br/>Lọc sân con trống"]
    LIVE --> AUTH{"Có token và còn sân?"}
    AUTH -->|"Có"| QUOTE["POST /api/bookings/quote<br/>Giá từ backend Java"]
    QUOTE --> P["Dựng proposal<br/>Không tạo đơn / không giữ chỗ"]
    AUTH -->|"Không"| ERR["Thông báo đăng nhập / hết chỗ"]
    ASK --> ENDNODE([END])
    F --> ENDNODE
    A --> ENDNODE
    QTEXT --> ENDNODE
    P --> ENDNODE
    ERR --> ENDNODE
```

Mỗi lượt chat chọn một nhánh. Tools thực thi một công cụ đã xác thực tham số. Công cụ thời tiết có thể kết hợp dự báo WeatherAPI.com và tuyến đường VietMap khi khách hỏi cả hai. Java phân giải địa danh và gọi VietMap. AI gửi tọa độ tới WeatherAPI.com, rồi dựng dự báo theo ngày và giờ chơi. Booking có thể kết thúc sớm khi thiếu thông tin hoặc lỗi báo giá và vẫn trả đề xuất khi nguồn dự báo gián đoạn. Chi tiết hợp đồng nằm trong [công cụ trợ lý](../agent-tools.md).

| Phần | Vai trò thực tế |
|---|---|
| `api/main.py` | Tạo graph một lần cho tiến trình; lifespan nạp trước; sync `POST /chat`; trả response chọn lọc |
| `graph/build.py` | Tạo dependency và compile `StateGraph(AgentState)`; nhận dependency giả cho test |
| `graph/state.py` | Input gồm `message`, `history`, `today`, `auth_token`, `location`. Kết quả có thể gồm `tool` |
| `graph/nodes.py` | Logic router, RAG, extract, kiểm điều kiện, gọi API, dựng proposal |
| `tools/` | Schema, chọn sân, đọc lịch trống/lịch cá nhân và dựng nội dung tra cứu |
| `graph/prompts.py` | Nội dung prompt, nhãn intent, schema JSON trích xuất |
| `booking/planner.py` | Slot 30 phút, tối đa 240 phút, không qua nửa đêm; kiểm quá khứ và giao khoảng `[start,end)` |
| `llm/factory.py` | Provider chính và provider dự phòng khi `complete()` ném `LLMError` |
| `retrieval.py` | Cache một vector store/embedding model trong tiến trình |

`ChatRequest` nhận message dài 1–2.000 ký tự và tối đa 20 phần tử history. Flutter gửi tối đa 8 tin trước đó và các bước gọi LLM dùng cùng cửa sổ 8 tin với vai trò gốc. Phản hồi lịch đặt cá nhân được bỏ trước khi dựng prompt. Router có thể viết lại câu hỏi nối tiếp thành `search_query` cho Qdrant. Các bước trả lời vẫn nhận tin nhắn gốc của khách. Không có session ID, checkpointer hay bộ nhớ hội thoại lưu trên server. `today` dùng đồng hồ máy.

Ngày tương đối như “mai” hiện do **LLM trích thành `YYYY-MM-DD`**. Python kiểm định ngày và tính các slot; không có parser Python riêng chuyển “mai/thứ bảy”. Đây là điểm README diễn giải rộng hơn mã.

API trả `sources` từ `context[].doc_id`. Nhánh booking hiện không điền `context`, nên thường không trả nguồn, dù có truy hồi hồ sơ. `debug` chưa được node sử dụng.

## 3. LLM và lỗi

`OpenAICompatProvider` gọi `/chat/completions`. Mã hỗ trợ `qwen`, `openrouter`, `gemini`, `fake`. Giá trị mặc định trong `config.py` là Qwen; `.env.example` chọn OpenRouter; provider thực chạy phụ thuộc môi trường, không kết luận chỉ từ file ví dụ.

`FallbackProvider` đổi sang secondary theo **từng lần gọi**, không đổi cả phiên. Bỏ secondary nếu cùng tên, để trống hoặc là HTTP provider chưa có API key. Nội dung rỗng/null được client chuyển thành `LLMError`; OpenRouter tắt reasoning mặc định theo cấu hình mã.

| Lỗi | Cách xử lý hiện tại |
|---|---|
| HTTP LLM, key thiếu, response sai cấu trúc, content rỗng | `LLMError`; có thể gọi secondary |
| JSON router sai hoặc nhãn không hợp lệ | Router chuyển FAQ; parse JSON diễn ra ngoài wrapper fallback |
| FAQ/advisory/extract lỗi LLM sau fallback | Trả thông báo trợ lý bận |
| LLM hỏi bù lỗi | Dùng mẫu câu hỏi Python |
| API Java lỗi | Booking trả câu thông báo, không dựng proposal |
| Qdrant lỗi, collection thiếu, lỗi embedding | Chưa có xử lý suy giảm riêng trong node; có thể làm request lỗi |

Không có streaming. `/healthz` trả cấu hình và `status=ok`; không thực sự probe LLM, Java, SQL hay sự tồn tại collection. Warmup graph tải embedding, không chứng minh các dependency ngoài đã sẵn sàng.

## 4. Luồng booking qua hai service

```mermaid
sequenceDiagram
    autonumber
    actor U as Người dùng
    participant C as App Flutter
    participant A as AI graph
    participant L as LLM
    participant Q as Qdrant
    participant J as Backend Java
    participant D as SQL Server
    U->>C: Muốn đặt sân, ngày, giờ, thời lượng
    C->>A: POST /chat + history + Authorization
    A->>L: Router phân loại
    L-->>A: booking
    A->>Q: san_profile top-4 làm gợi ý
    A->>L: Trích JSON từ hội thoại
    L-->>A: club_name, date, time_start, duration_minutes
    alt Thiếu trường
        A-->>C: Hỏi lại, proposal=null
    else Đủ trường
        A->>Q: Resolve club top-1
        Q-->>A: Hồ sơ có san_id và open_hours
        A->>A: Cắt slot 30 phút, kiểm giờ/ngày
        A->>J: GET /api/fields/{clubId}/prices
        J-->>A: nameField, timeRange, price
        A->>J: GET /api/bookings/booked-fields?clubId=
        J-->>A: booking_date, field_id, time_start, time_end
        A->>A: Chọn sân con trống đầu tiên theo tên
        A->>J: POST /api/bookings/quote + JWT người dùng
        J->>D: Đọc bảng giá
        J-->>A: totalHour, totalPrice, items
        A-->>C: answer + proposal, chưa lưu đơn
        C-->>U: Hiển thị đề xuất theo hợp đồng client
        U->>C: Xác nhận
        C->>J: POST /api/bookings + JWT + Idempotency-Key
        J->>J: Lấy userId từ JWT, tra key, tính lại giá
        J->>D: Lưu booking, booking_detail, idempotency
        J->>J: Phát BookingCreatedEvent, listener đồng bộ
        J-->>C: Booking đã tạo
    end
```

**Chưa thấy bước kiểm trùng slot hoặc khóa lịch ở `createBooking()`** trong source hiện tại. Idempotency hỗ trợ retry cùng key; không tự ngăn hai key khác nhau đặt cùng sân/ngày/giờ. Không thể khẳng định DB ngoài repo có trigger/constraint bổ sung nếu chưa kiểm tra trực tiếp.

Backend tính lại giá khi tạo đơn. Flutter gửi `expectedTotalPrice` từ quote lẻ hoặc `quoteCode` cho chuỗi định kỳ để Java phát hiện giá thay đổi. `proposal` mô tả lịch tìm được tại thời điểm tra cứu. Hồ sơ `proposal.court` lấy ảnh và thông tin từ danh mục Java theo `clubId`. Khi có `proposal.recurring`, Flutter hiển thị từng ngày rồi gửi cả chuỗi cho Java sau một lần xác nhận.

Nguồn: [BookingController](../../demo/src/main/java/com/example/demo/controller/BookingController.java), [BookingServiceImpl](../../demo/src/main/java/com/example/demo/service/BookingServiceImpl.java), [PricingServiceImpl](../../demo/src/main/java/com/example/demo/service/PricingServiceImpl.java).

## 5. Nguồn dữ liệu và quyền quyết định

```mermaid
flowchart LR
    FAQ["data/faq.yaml"] --> DOC["Document có doc_id ổn định"]
    DB[("SQL Server<br/>san · sanField · field · timeSlot")] -->|"SELECT lúc ingest"| DOC
    DOC --> EMB["Embedder<br/>e5 query/passage prefix<br/>Chuẩn hóa none / augment / fold"]
    EMB --> QD[("Qdrant<br/>faq và san_profile tách collection")]
    QD -->|"Snapshot cho FAQ / tư vấn / resolve club"| AG["AI graph"]
    DB -->|"Đọc bảng giá trực tiếp"| PR["PricingService Java"]
    PR -->|"Giá quote"| AG
    PR -->|"Giá tính lại lúc lưu"| BK["Booking Java"]
```

| Thông tin | Nguồn quyết định |
|---|---|
| Ý định và dữ liệu người dùng diễn đạt | LLM; Python kiểm lại các trường/giờ trong booking |
| Ngữ liệu FAQ và tư vấn | Snapshot Qdrant từ FAQ YAML và SQL ở lần ingest gần nhất |
| Các sân con ứng viên và lịch bận | API Java gọi trực tiếp trong nhánh booking |
| Giá đề xuất | `POST /api/bookings/quote` |
| Giá booking lưu | Java `PricingService` gọi lại khi tạo đơn; bỏ qua giá từ client |
| Người đặt/đánh giá/khởi tạo thanh toán | Principal JWT của khách hàng trên Java |
| Đã thanh toán hay chưa | `payment_transaction.status`, từ xử lý MoMo IPN/query |

Collection mang tên `{prefix}_{kind}__{model_slug}_{dim}_{normalize}`. E5 dùng `query: ` cho truy vấn, `passage: ` cho tài liệu. `fold` chỉ đổi văn bản lúc embedding; payload vẫn giữ dấu. CLI ingest **xóa và tạo lại collection được chọn** rồi upsert UUID sinh từ doc_id. Không có đồng bộ tự động sau khi đổi giá, review hoặc thêm sân.

Hồ sơ AI hiện đọc `san.rating` cũ; API danh sách sân tính `diemTrungBinh` từ `danhGia`. Ingest lọc `status=1`, API danh sách sân chỉ lọc `nameSan IS NOT NULL`. Vì thế hai bên có thể khác cả tập sân lẫn số sao.

## 6. Backend, thanh toán và thông báo

Java dùng cấu trúc `controller → service/iservice → service/*Impl → repository → SQL Server`. DTO ở `dto/request` và `dto/response`; `GlobalExceptionHandler` dịch lỗi service sang HTTP. Không phải mọi response đều bọc `ApiResponse`: nhiều API trả list/entity trực tiếp theo hợp đồng cũ.

Tạo booking và tạo giao dịch MoMo là hai request/transaction riêng. `payment_method` ghi lựa chọn lúc đặt. Cột `payment_transaction.status` phản ánh kết quả thanh toán. Một booking có thể giữ lịch sử nhiều lần thử. Java khóa dòng booking khi tạo, query và xử lý IPN, ưu tiên giao dịch đã trả tiền hoặc đang chờ. Flutter dùng chung hộp MoMo cho đặt thủ công và trợ lý. AI chỉ gọi API tóm tắt theo mã đơn và JWT. [Kế hoạch thanh toán](../plans/assistant-payment.md)

```mermaid
stateDiagram-v2
    [*] --> PENDING: MoMo create thành công và lưu transaction
    PENDING --> PAID: IPN resultCode 0 hoặc query isPaid
    PENDING --> FAILED: IPN khác 0 hoặc query không paid/pending
    PENDING --> PENDING: Query lỗi mạng hoặc resultCode 1000
    PAID --> [*]: Kết quả đã chốt
    FAILED --> [*]: Kết quả đã chốt
```

`create-momo` nhận query param tên `bookingId` nhưng giá trị là chuỗi `BOOK_<id>_<timestamp>`. Java kiểm chủ booking, đọc amount từ `booking.total_price`, dùng HMAC và Feign gọi MoMo. Retry cùng orderId trả transaction đã có. `check-status` kiểm chủ trước khi gọi MoMo; đơn không tồn tại hoặc không thuộc người gọi có cùng response pending HTTP 200. Điều này không loại bỏ HTTP 401 nếu chưa đăng nhập hoặc các lỗi ngoài dự kiến.

IPN không có JWT; service kiểm HMAC. Controller trả 204 cho cả chữ ký sai/không xử lý được nếu service trả boolean bình thường. Kết quả đã final được bỏ qua khi nhận lại tuần tự; chưa có khóa/version chứng minh xử lý đồng thời IPN và polling an toàn.

`BookingCreatedEvent` và `PaymentSucceededEvent` gọi listener `@EventListener` đồng bộ trong transaction đang chạy. Listener gọi `NotificationServiceImpl`: lưu bảng `notifications`, gửi FCM nếu user có token. Chưa có after-commit/outbox/retry. Listener hiện **không gọi** `ChuSanNotificationServiceImpl`; service push chủ sân tồn tại nhưng chưa được nối vào luồng booking. `NotificationController` hoàn toàn bị comment, nên chưa có API đọc/đánh dấu thông báo.

## 7. Mô hình dữ liệu tối thiểu để đọc luồng

```mermaid
erDiagram
    users ||--o{ booking : "user_id"
    chuSan ||--o{ san : "chu_san_id theo SQL"
    san ||--o{ sanField : "sanId"
    field ||--o{ sanField : "fieldId"
    sanField ||--o{ timeSlot : "sanFieldId"
    san ||--o{ booking : "club_id"
    booking ||--o{ booking_detail : "booking_id"
    booking ||--o{ payment_transaction : "booking_id"
    booking ||--o{ booking_idempotency : "booking_id"
    users ||--o{ danhGia : "user_id"
    san ||--o{ danhGia : "san_id"
    users ||--o{ notifications : "user_id"
    chuSan ||--o{ ChuSanFcmToken : "ChuSanId"
```

Các cạnh trên là quan hệ logic đọc từ entity/native SQL/migration; không khẳng định tất cả đều có khóa ngoại thật. Repo không chứa DDL đầy đủ của DB hiện hữu. `booking_detail.field_id` là **tên sân con dạng chuỗi** như `A1`, không phải khóa số `field.fieldId`. `clubId` của API booking trỏ `san.id`.

Migrations `001–009` chạy thủ công; pom chưa có Flyway/Liquibase, cấu hình `ddl-auto=none`. File tồn tại không chứng minh đã áp dụng lên DB.

## 8. Tài liệu đi sâu và kiểm chứng

- [Bản đồ tính năng và API](../context/feature-map.md).
- [Điểm chưa khớp và giới hạn đã quan sát](../context/known-gaps.md).
- [Checkpoint khôi phục ngữ cảnh](../context/checkpoint.md).
- [Skill tổng quan](../../skills/datsan-system-context/SKILL.md), từ đó chọn miền cần đọc.
- [Danh sách skill, gói .skill và cách dùng](../context/skills-guide.md).

Đã chạy test có sẵn bằng Python trong `.venv`: **45 passed**. Các test dùng FakeProvider/FakeStore/FakeApi, không chứng minh tích hợp thật với Flutter, Java, SQL, Qdrant hoặc provider. Không khởi động backend hay chạy migration/ingest trong lần khảo sát này.
