# Kiến trúc hệ thống và workflow phát triển

```mermaid
flowchart LR
    UI["Flutter"] --> CHAT["FastAPI /chat"]
    CHAT --> GRAPH["LangGraph: router → FAQ, tư vấn, đề xuất hoặc tools"]
    GRAPH --> RAG[("Qdrant")]
    GRAPH -->|"Tra cứu, lịch và quote"| JAVA["Spring Boot"]
    GRAPH -->|"Proposal"| UI
    UI -->|"Xác nhận tạo đơn"| JAVA
    JAVA --> DB[("SQL Server")]
    JAVA <--> MOMO["MoMo"]
    JAVA --> FCM["Firebase FCM"]
```

Runtime AI đặt tool trong `ai-service/app/tools/`, client Java trong `ai-service/app/clients/`, state trong `app/graph/state.py` và prompt trong `app/graph/prompts.py`. LangGraph nhận history từ client mỗi lượt. Xem [sơ đồ runtime](architecture/orchestrator.md) và [hợp đồng tool](agent-tools.md).

Flutter nằm trong `app_dat_san_master/`. Xem cấu trúc app, điểm vào và các API đã nối tại [ngữ cảnh frontend](context/flutter.md).

Chi tiết sân dùng ảnh qua Spring Boot và VietMap. Java giữ khóa, tra địa chỉ và dựng ảnh. Cộng đồng gọi Java để mở kèo từ khung giờ đã đặt, giữ hoặc trả chỗ. SQL Server giữ quan hệ với đơn và số chỗ đã nhận. [Luồng bản đồ và Xé vé](plans/court-map-community.md)

Route `/voice/chat` kiểm phiên ở Java, dùng OpenRouter phiên âm, rồi gọi cùng orchestrator với `/chat`. Nếu app có đề xuất đang chờ, một quy tắc nhận diện câu lệnh trong Python trả quyết định cho app. TTS đọc câu trả lời hoặc thông báo xác nhận. Xem [sơ đồ voice và hợp đồng](voice.md).

```mermaid
flowchart LR
    T["Task và tiêu chí nghiệm thu"] --> P["Plan · Codex chỉ đọc"]
    P --> I["Implement · Codex sửa trong workspace"]
    I --> V{"Verify · test và eval offline"}
    V -->|"Lỗi có thể sửa"| I
    V -->|"Pass"| R{"Review · Codex chỉ đọc"}
    R -->|"Yêu cầu chỉnh sửa"| I
    R -->|"Chấp nhận"| O["Báo cáo và checkpoint"]
    V -->|"Môi trường thiếu"| B["Dừng và giữ log"]
    I -->|"Hết lượt"| B
```

Runner lưu kế hoạch, kết quả từng lượt và diff theo mốc đầu nhiệm vụ trong `.harness/runs/`. Scope mặc định chạy cả hai service. Nếu chọn một service nhưng diff chạm service còn lại, vòng kiểm tra mở rộng sang cả hai. Hook `Stop` bổ sung phản hồi cho phiên tương tác khi được bật. Xem [cách chạy và đọc kết quả](harness.md).
