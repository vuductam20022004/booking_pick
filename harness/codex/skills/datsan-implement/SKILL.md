---
name: datsan-implement
description: Triển khai một bước đã chọn trong kế hoạch thay đổi Đặt sân, kiểm tra bước đó và bàn giao kết quả cho verify.
---

# Triển khai một bước

Đọc kế hoạch, tiêu chí nghiệm thu, checkpoint và file thuộc bước đang làm. Giữ thay đổi đang có của người dùng. Bảo vệ hợp đồng hiện hành ở ranh giới Python, Java và Flutter. Chỉ thêm test khi có hành vi mà các kiểm tra hiện có bỏ sót.

Sửa một bước, chạy kiểm tra gần nhất và ghi file đã đổi, bằng chứng và phần còn lại. Khi được gọi riêng, dừng sau bước này. Khi đang trong vòng tự động, chuyển sang bước kế tiếp hoặc sửa lỗi có bằng chứng thuộc phạm vi rồi kiểm lại.
