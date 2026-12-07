---
name: datsan-review
description: Review diff của một nhiệm vụ Đặt sân sau khi kiểm tra, tìm lỗi hồi quy và xác nhận tiêu chí nghiệm thu trước khi bàn giao.
---

# Review diff Đặt sân

Đọc yêu cầu, kế hoạch, diff của riêng nhiệm vụ và report kiểm tra. Nếu có `task.diff` do runner tạo, dùng nó làm mốc để tránh review thay đổi tồn tại trước. Mở file thật khi cần đủ ngữ cảnh.

Rà hợp đồng API, quyền sở hữu dữ liệu, giá từ server, lỗi/retry, transaction và ranh giới AI chỉ đề xuất theo miền bị chạm. Trả finding có vị trí, tác động và cách kiểm chứng, ưu tiên vấn đề khiến tiêu chí nghiệm thu chưa đạt. Nếu đủ bằng chứng, xác nhận và nêu phần tích hợp chưa kiểm.
