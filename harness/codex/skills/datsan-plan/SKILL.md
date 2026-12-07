---
name: datsan-plan
description: Lập kế hoạch theo từng bước và tiêu chí kiểm chứng cho một yêu cầu thay đổi dự án Đặt sân trước khi triển khai.
---

# Lập kế hoạch Đặt sân

Đọc `AGENTS.md`, `docs/spec.md`, checkpoint và skill đúng miền. Đối chiếu working tree và đọc đường đi từ request qua Java/Python đến đầu ra. Ghi phạm vi, hành vi trước/sau, điều kiện nghiệm thu quan sát được và bước nhỏ nhất để triển khai. Chọn lệnh kiểm thực tế cho mỗi bước.

Khi được gọi riêng, kết thúc sau khi đưa kế hoạch. Khi `$datsan-loop` hoặc runner đang điều phối, chuyển kế hoạch và tiêu chí nghiệm thu sang bước triển khai. Ghi rõ điểm cần người dùng quyết định khi nó làm thay đổi hợp đồng nghiệp vụ.
