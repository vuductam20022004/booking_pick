# Thanh toán MoMo từ trợ lý

## Kế hoạch

1. Thêm API đọc trạng thái và số tiền theo mã đơn thuộc khách đang đăng nhập. Dùng chung đường tạo MoMo hiện có cho app. Khi thanh toán lại, Java dùng giao dịch đang chờ hoặc trả trạng thái đã trả tiền, đồng thời tuần tự hóa việc tạo giao dịch theo đơn.
2. Nối công cụ `booking_payment` vào chat chữ và voice. Trợ lý hỏi mã đơn khi chưa xác định được và trả thẻ từ dữ liệu Java. Giữ dữ liệu tra cứu ngoài prompt lượt sau.
3. Hiện nút MoMo ngay sau xác nhận đặt sân trong chat. Hiện danh sách từng buổi cho đơn định kỳ. Dùng chung QR, mở ứng dụng/trình duyệt và cập nhật trạng thái từ backend với màn đặt thủ công.
4. Kiểm thử quyền sở hữu, tạo lặp và retry, kết quả MoMo, hợp đồng chữ/voice và giao diện. Cập nhật checkpoint sau khi kiểm chứng.

## Tiêu chí nghiệm thu

- Khách có thể gõ hoặc nói “Thanh toán đơn 123” và thấy số tiền, trạng thái và nút mở MoMo của đúng đơn. Khi thiếu mã, khách có thể hỏi lịch đặt để lấy mã.
- Xác nhận đặt sân trả lại mã đơn và lựa chọn thanh toán. Chuỗi định kỳ hiển thị từng đơn để chọn thanh toán riêng.
- Java lấy danh tính từ JWT và số tiền từ đơn đã ghi. Java dùng dữ liệu giao dịch MoMo đã xác minh để báo đã thanh toán. Khi mã không thuộc khách, API đọc trả phản hồi như mã không tồn tại.
- Mở đồng thời từ chat và màn đặt thủ công, hoặc bấm thử lại sau lỗi mạng, giữ cùng giao dịch đang chờ. Sau lỗi cuối từ MoMo có thể tạo lần thử mới. Giao dịch đã thanh toán hiện biên nhận trạng thái và không mở lại QR.

## Kiểm chứng

- Harness offline đạt 98 test Python, 4 chat eval và 20 test Java. Flutter đạt 65 test, gồm thẻ PAID và luồng checkout đợi kết quả thật từ API.
- SQL Server tạm và MoMo giả lập kiểm JWT chủ đơn, số tiền từ đơn, hai checkout đồng thời, retry sau lỗi gateway, mã chờ, IPN sai chữ ký hoặc sai số tiền, giao dịch hết hạn và IPN chạy đồng thời với poll.
- Qwen qua OpenRouter tìm đúng giao dịch trên Java khi khách đọc mã đơn hoặc nhắc “đơn vừa đặt”. Voice đã kiểm qua hợp đồng FastAPI và dữ liệu thoại giả lập.
- Giao dịch tiền thật và callback MoMo qua URL public chưa được kiểm. [Khóa retry của MoMo](https://developers.momo.vn/v3/vi/docs/payment/api/result-handling/idempotency/) · [Các mã kết quả MoMo](https://developers.momo.vn/v3/vi/docs/payment/api/result-handling/resultcode/)

Đóng gói Java bằng `mvn -f demo/pom.xml -o -DskipTests package` rồi chạy `ai-service/.venv/Scripts/python.exe -B evals/integration/assistant_payment.py --live-agent`. Bỏ tùy chọn `--live-agent` để chạy hoàn toàn với MoMo giả lập và DB tạm, không gọi OpenRouter.
