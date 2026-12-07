# Sử dụng bộ skill của dự án

Các skill được lưu trong `skills/<tên>/SKILL.md`; `AGENTS.md` ở gốc repo hướng dẫn chọn skill đúng miền. Reference đi cùng mỗi skill lưu ngữ cảnh chi tiết, hợp đồng, đường dẫn code và các giới hạn đã thấy trong mã.

## Danh sách

| Miền | Hướng dẫn đọc được | Gói xuất `.skill` |
|---|---|---|
| Tổng quan và khôi phục context | [datsan-system-context](../../skills/datsan-system-context/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-system-context.skill) |
| Graph AI, chat, LLM, proposal | [datsan-ai-orchestrator](../../skills/datsan-ai-orchestrator/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-ai-orchestrator.skill) |
| RAG, FAQ, embedding, ingest, eval | [datsan-rag-knowledge](../../skills/datsan-rag-knowledge/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-rag-knowledge.skill) |
| Booking, giá, lịch sử, key chống lặp | [datsan-booking-pricing](../../skills/datsan-booking-pricing/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-booking-pricing.skill) |
| Tài khoản, JWT và quyền | [datsan-auth-accounts](../../skills/datsan-auth-accounts/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-auth-accounts.skill) |
| MoMo, event, notification, FCM | [datsan-payments-notifications](../../skills/datsan-payments-notifications/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-payments-notifications.skill) |
| Sân, khoảng cách và đánh giá | [datsan-catalog-reviews](../../skills/datsan-catalog-reviews/SKILL.md) | [Tải gói](../../artifacts/skills/datsan-catalog-reviews.skill) |

`.skill` ở đây là file ZIP chứa thư mục tên skill với `SKILL.md` và `references/context.md`. Bản làm việc trong repo là nguồn để chỉnh sửa; sau khi chỉnh, cần xuất lại gói nếu muốn mang bản mới đi. Các skill cần source dự án để đối chiếu, nên giữ chúng cùng repo hoặc cung cấp gốc repo khi dùng ở môi trường khác.

## Bắt đầu phiên tiếp theo

Có thể dùng yêu cầu:

> Đọc AGENTS.md và docs/context/checkpoint.md, dùng skill datsan-booking-pricing trong repo để tiếp tục tính năng [mô tả]. Đối chiếu mã hiện tại trước khi sửa.

Đổi tên skill theo miền đang làm. Với một tính năng nối nhiều miền, đọc các reference liên quan, ví dụ booking + AI hoặc payment + auth. Tài liệu này giúp khôi phục ngữ cảnh bằng file; quyết định mới cần được ghi lại vào checkpoint và reference tương ứng.

## Sơ đồ và bản đồ để tra cứu

- [Orchestrator toàn hệ thống và 6 sơ đồ chi tiết](../architecture/orchestrator.md). Các nguồn Mermaid `.mmd` nằm cùng thư mục `docs/architecture/`.
- [Bản đồ API và file chức năng](feature-map.md).
- [Điểm chưa khớp mã và giới hạn](known-gaps.md).
- [Checkpoint bàn giao](checkpoint.md).
- [Danh mục 171 file và fingerprint](source-inventory.json).

Bộ tài liệu được lập ngày 13/11/2026. Mã có thể thay đổi; khi tiếp tục tính năng hãy đọc lại các file liên quan. Không cần nạp toàn bộ reference của cả 7 miền vào cùng một phiên.
