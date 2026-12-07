---
name: datsan-verify
description: Chạy và diễn giải kiểm chứng offline của Java, Python và chat eval cho một thay đổi Đặt sân.
---

# Kiểm chứng Đặt sân

Từ gốc repo chạy `.\evals\run.cmd --scope all`. Dùng `ai` hoặc `java` khi diff chỉ chạm một service. Kiểm exit code và `verify.json` trong thư mục được in. Đọc log lỗi, tách lỗi hạ tầng khỏi lỗi code và ghi kiểm tra nào chưa chạy.

Java compile/test offline với Maven và loại trừ Spring context cần DB/Firebase. Chat eval chạy FastAPI thật với fixtures tại `evals/cases`. Có thể chạy retrieval thật riêng theo hướng dẫn trong `docs/harness.md` khi điều kiện môi trường đã sẵn sàng. Trả lại lỗi và đường dẫn log cho bước sửa.
