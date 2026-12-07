# Đánh giá sân sau khi thanh toán

Khách có thể chấm từ 1 đến 5 sao ngay khi hệ thống xác nhận một đơn của họ tại sân đã thanh toán thành công. Mỗi tài khoản có một đánh giá cho mỗi sân. Chấm lại sẽ cập nhật điểm và bình luận của đánh giá cũ.

| Bước | Thay đổi | Tiêu chí nghiệm thu |
|---|---|---|
| 1. Chốt quyền ghi | Kiểm đơn của khách tại đúng sân có giao dịch `PAID` trong cùng truy vấn. Lấy danh tính từ JWT. | Đơn chưa có giao dịch, `PENDING`, `FAILED`, tiền của khách khác hoặc đơn ở sân khác đều trả 403. Một giao dịch `PAID` của đúng đơn đủ để mở đánh giá. |
| 2. Nối lịch sử và lưu sao | Thêm `canReview` cho từng dòng lịch sử. Giữ endpoint ghi hiện có và khóa theo người gửi trong transaction để xử lý gửi song song. | Nhiều giao dịch cho cùng đơn vẫn trả một dòng mỗi slot. Gửi lặp hoặc song song cập nhật cùng đánh giá. Danh sách nhận xét và điểm trung bình phản ánh kết quả đã lưu. |
| 3. Kiểm và bàn giao app | Kiểm quyền, validation và phản hồi lịch sử bằng suite Java, rồi kiểm truy vấn và API với dữ liệu thử trên SQL Server. | Backend nhận số sao nguyên 1–5. Có hợp đồng đủ để app hiển thị nút, gửi đánh giá và tải điểm mới. Flutter cần được nối trong repo của ứng dụng. |

## Hợp đồng tích hợp

- App tải lại `GET /api/bookings/booked-user` sau khi thanh toán đã được xác nhận. `canReview: true` nghĩa là đơn của dòng lịch sử đó có giao dịch `PAID`. Các slot của cùng đơn nhận cùng giá trị.
- Khi khách chấm sao, app gửi JWT và gọi `POST /api/reviews` với `san_id` bằng `sanId` trong lịch sử, `soSao` và `binhLuan` tùy chọn.
- HTTP 200 xác nhận đã lưu. HTTP 401 yêu cầu đăng nhập, 403 cho biết khách chưa có đơn thanh toán thành công tại sân, 400 cho dữ liệu không hợp lệ.
- Sau khi lưu, app đọc `GET /api/reviews/{sanId}` để lấy đánh giá và `GET /api/sans` để lấy lại `diemTrungBinh` và `soLuotDanhGia`.

```json
{"san_id": 3, "soSao": 5, "binhLuan": "Mặt sân tốt"}
```

Quyền này mở ở thời điểm `PAID`, kể cả khi ngày chơi còn ở tương lai. Quy tắc áp dụng cho lần ghi mới và lần sửa. Đánh giá lịch sử vẫn được đọc như hiện tại. Backend dùng schema từ migration 002 cho nguồn thanh toán.

## Kết quả kiểm chứng ngày 24/11/2026

- `./evals/run.cmd --scope all` qua 9 test Java, 78 test Python và 4 ca hợp đồng chat. Maven đóng gói backend thành công.
- API Java chạy trên SQL Server kiểm thử với schema lấy từ DB dev và dữ liệu giả lập. Kiểm được JWT, đơn thiếu giao dịch, `PENDING`, `FAILED`, `PAID` của đúng và khác khách, sai sân, số sao không hợp lệ và cờ `canReview` qua lịch sử.
- Hai lượt chấm đồng thời đều nhận 200 và tạo một dòng đánh giá. Chấm lại giữ một đánh giá. Khi hai khách chấm 3 và 4 sao, API danh mục trả 3,5 sao và 2 lượt. SQL Server kiểm thử đã được dọn sau khi chạy.
- Trạng thái thanh toán của bài thử được dựng trong DB kiểm thử. Kiểm UI và hành trình từ màn hình thanh toán cần source Flutter.
