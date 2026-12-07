---
name: datsan-loop
description: Điều phối đầy đủ một nhiệm vụ phát triển Đặt sân từ plan qua implement, offline verification, review và sửa theo phản hồi trong phiên Codex.
---

# Vòng feedback Đặt sân

Đọc `AGENTS.md`, `docs/harness.md`, checkpoint và bốn skill workflow trong `harness/codex/skills/`. Trong phiên hiện tại, tự thực hiện plan → implement từng bước → verify → review. Ghi nhận các thay đổi có trước khi triển khai. Với vòng tự động ở terminal, dùng `harness/run.cmd` và một file task theo mẫu.

Lặp sửa và kiểm lại tối đa ba lượt theo mặc định. Chỉ báo hoàn thành khi tiêu chí nghiệm thu có bằng chứng và review không còn vấn đề chặn. Khi có lỗi môi trường, thay đổi phạm vi nghiệp vụ hoặc hết lượt, bàn giao lý do, kết quả thực và bước tiếp theo trong checkpoint. Giữ các thao tác ghi ra hệ thống ngoài repo trong phạm vi được người dùng giao.
