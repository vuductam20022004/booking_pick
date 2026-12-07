# Quyết định của dự án

| Quyết định | Lý do và hệ quả |
|---|---|
| Java sở hữu danh tính, giá và thao tác ghi booking | Quote và tạo đơn dùng cùng logic giá. Đơn ghi từ principal xác thực và giá Java tính lại |
| AI trả đề xuất sau khi kiểm lịch và hỏi giá | App gọi đường tạo đơn sau khi khách xác nhận. Proposal là dữ liệu phản hồi của chat |
| Thanh toán từ trợ lý dùng cùng checkout MoMo với đặt thủ công | Java xác nhận chủ đơn, lấy tổng đã lưu và quản lý mã giao dịch. Người dùng mở MoMo trên thẻ của app. AI đọc trạng thái đã lưu. Lịch định kỳ thanh toán theo từng mã đơn |
| LangGraph chọn một nhánh mỗi lượt | FAQ, tư vấn, booking và tools có đầu vào chung. History do client gửi |
| Một công cụ tra cứu mỗi lượt | Model chọn công cụ và tham số. Python kiểm schema, gọi API định sẵn và dựng câu trả lời |
| Voice chat dùng cùng orchestrator với chat chữ | OpenRouter thực hiện STT/TTS tiếng Việt. Java xác thực JWT trước khi dùng audio. Khi TTS lỗi, vẫn trả được câu trả lời chữ |
| Chat và voice dùng chung khóa OpenRouter | Môi trường test Đặt sân dùng Qwen 3.7 Flash cho hội thoại từ 05/12/2026. STT dùng GPT-4o Mini Transcribe và TTS dùng GPT Audio Mini qua cùng gateway. Model chat lấy từ `OPENROUTER_CHAT_MODEL` |
| Dùng cửa sổ 8 tin nhắn cho hội thoại | Flutter gửi 8 tin gần nhất từ phiên hiện tại. Các bước suy luận dùng cùng cửa sổ. Router có thể làm rõ tham chiếu để truy hồi Qdrant |
| Xác nhận bằng giọng nói gắn với thẻ đang chờ | So cả câu xác nhận trong Python và trả quyết định kèm UUID để app đối chiếu. App gửi yêu cầu đặt qua Java với idempotency như nút xác nhận |
| Giữ nhãn `intent` tương thích client | Lượt dùng tool trả `intent: "advisory"` và metadata `tool`. Lịch cá nhân xác thực qua Java và chỉ đưa các trường cần hiển thị vào câu trả lời |
| RAG dùng snapshot Qdrant để trả lời và tìm hồ sơ | Bảng giá thực tế để đặt sân đến từ quote của Java |
| Idempotency dùng cho retry request | Kiểm trùng slot lúc ghi đơn là yêu cầu riêng. Bảo đảm hiện tại được ghi trong [known gaps](context/known-gaps.md) |
| Workflow phát triển dùng Codex | `AGENTS.md` giữ ngữ cảnh dùng chung. Skill và hook được đặt theo vị trí discovery của Codex |
| Runner dùng CLI theo từng vai trò | Plan và review chỉ đọc. Implement dùng workspace-write. Lệnh kiểm trả exit code độc lập với nội dung agent báo cáo |
| Dự án dùng workspace-write và approval never | Theo yêu cầu ngày 23/11/2026, cấu hình đặt ở `.codex/config.toml` để phiên trong repo tự chạy theo sandbox hiện hành |
| Offline là mặc định của vòng phát triển | Python dùng test doubles, Java dùng cache Maven. Kiểm hạ tầng thật tùy thuộc môi trường của nhiệm vụ |
| Xé vé gắn với khung giờ trong đơn | Người đặt mở kèo và xác định số chỗ khách. SQL Server tuần tự hóa yêu cầu giữ chỗ theo kèo. Giá và thanh toán của đơn vẫn do luồng booking quản lý |
| Tin nhắn riêng yêu cầu kết bạn hai phía | Người nhận chấp nhận lời mời. Mỗi cặp có một quan hệ và truy cập hội thoại bằng JWT khách. Flutter tải tin mới khi đang mở hội thoại |
| Diff lấy mốc trước khi triển khai | Review chỉ tập trung vào file thay đổi trong nhiệm vụ, kể cả khi repo đang có sửa đổi hoặc file chưa track |

Khi thay đổi một quyết định nghiệp vụ, ghi ngày, yêu cầu làm thay đổi quyết định, tác động lên bên gọi và kết quả kiểm chứng. Cập nhật [spec](spec.md) hoặc [kiến trúc](architecture.md) ở phần có liên quan.
