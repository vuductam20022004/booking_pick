# Ngữ cảnh dự án Đặt sân

Workspace có backend Java trong `demo/`, AI service Python trong `ai-service/` và frontend Flutter trong `app_dat_san_master/`. Flutter có Git riêng và [ngữ cảnh riêng](docs/context/flutter.md).
Đọc mã ở working tree hiện tại; `.claude/worktrees/` là checkout riêng, không phải nguồn chính.

## Workflow Codex

- Xem [phạm vi và tiêu chí hoàn thành](docs/spec.md), [kiến trúc](docs/architecture.md) và [quyết định](docs/decisions.md).
- Dùng `$datsan-plan`, `$datsan-implement`, `$datsan-verify`, `$datsan-review` theo từng bước hoặc `$datsan-loop` cho cả quá trình trong phiên Codex.
- Chạy `.\evals\run.cmd --scope all` để kiểm tra Java và Python offline. Chạy `.\harness\run.cmd --task <file.md>` để thực hiện một nhiệm vụ qua Codex CLI, kiểm tra và review tự động. Lệnh và cách đọc kết quả nằm trong [hướng dẫn harness](docs/harness.md).
- Kiểm thay đổi Flutter trong `app_dat_san_master/` bằng `flutter test` và `flutter analyze`.
- Đánh giá diff theo mốc đầu nhiệm vụ. Trả kết quả thật và ghi phần phụ thuộc môi trường chưa kiểm. Cập nhật checkpoint sau khi hoàn thành một chặng. Khi tiếp tục task từ runner, xem `.harness/latest.json` nếu file tồn tại.

## Khi bắt đầu hoặc tiếp tục một tính năng

Đọc `skills/datsan-system-context/SKILL.md`, rồi chọn skill đúng miền bên dưới.
Các skill được lưu cùng repo; đường dẫn trong hướng dẫn tính từ gốc repo, trừ liên kết Markdown.
`docs/context/checkpoint.md` lưu trạng thái bàn giao. Yêu cầu mới của người dùng được ưu tiên hơn checkpoint cũ.

| Công việc | Skill cần đọc |
|---|---|
| Kiến trúc, tìm luồng, khôi phục context | `skills/datsan-system-context/SKILL.md` |
| Frontend Flutter, Provider, màn hình và tích hợp API | `skills/datsan-flutter/SKILL.md` |
| Chat, router, state, prompt, LLM, proposal | `skills/datsan-ai-orchestrator/SKILL.md` |
| Embedding, Qdrant, ingest, FAQ, đánh giá truy hồi | `skills/datsan-rag-knowledge/SKILL.md` |
| Đặt sân, báo giá, lịch sử, Idempotency-Key | `skills/datsan-booking-pricing/SKILL.md` |
| Đăng nhập, JWT, khách hàng, chủ sân, phân quyền | `skills/datsan-auth-accounts/SKILL.md` |
| MoMo, IPN, trạng thái giao dịch, event, FCM | `skills/datsan-payments-notifications/SKILL.md` |
| Danh sách sân, khoảng cách, bảng giá công khai, đánh giá | `skills/datsan-catalog-reviews/SKILL.md` |

Chỉ nạp tài liệu của miền liên quan. Việc chạm nhiều miền thì đọc các skill tương ứng.
Skill là hướng dẫn làm việc, không phải sự cho phép tự sửa mọi vấn đề trong tài liệu.

## Những ranh giới cần giữ khi đọc mã

- Graph chọn **một** nhánh mỗi lượt trong FAQ, advisory, booking và tools. Nhánh tools chỉ thực thi một công cụ qua schema cho phép.
- AI hiện chỉ đọc backend và trả proposal. App xác nhận rồi gọi Java để tạo đơn.
- Lịch đặt cá nhân chỉ lấy danh tính từ JWT qua Java. Tọa độ và dữ liệu kết quả tool không đưa trực tiếp vào prompt.
- Giá ghi đơn tính lại ở Java; danh tính booking/review/payment lấy từ JWT.
- Java khóa theo cơ sở và kiểm giao lịch trong giao dịch khi tạo đơn lẻ hoặc chuỗi. Idempotency dùng để nhận lại biên nhận khi gửi lại yêu cầu.
- Tài liệu kiến trúc mới: `docs/architecture/orchestrator.md`. Các chỗ chưa khớp mã: `docs/context/known-gaps.md`.
- Không chép giá trị trong `.env`, cấu hình secret hoặc Firebase service-account vào tài liệu/ngữ cảnh.

Sau một chặng thay đổi đáng kể, cập nhật checkpoint: mục tiêu, phạm vi, quyết định, file đã đổi, kiểm chứng và bước tiếp theo. Khi thay đổi hợp đồng/luồng, cập nhật tài liệu và reference của skill liên quan. Giữ nguyên thay đổi sẵn có của người dùng.
