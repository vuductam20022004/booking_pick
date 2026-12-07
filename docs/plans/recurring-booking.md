# Đặt sân cố định hằng tuần

1. Java tạo lịch theo thứ từ ngày đầu đến ngày kết thúc. Mỗi chuỗi có từ 2 đến 26 buổi, dùng cùng sân con và khung giờ. Báo giá hiển thị ngày bận, giá từng buổi và tổng tiền. Một lần xác nhận tạo toàn bộ đơn trả tại sân trong cùng giao dịch. Java khóa lịch theo cơ sở, kiểm lại giá và giao lịch trước khi ghi, và trả cùng biên nhận khi gửi lại khóa idempotency.
2. Flutter thêm lối đặt định kỳ từ khung giờ thủ công đã chọn. Màn xem trước hiển thị ngày lặp, số buổi, giá, ngày bị trùng và nút xác nhận. Từng buổi xuất hiện trong lịch sử như đơn đặt thông thường.
3. Agent hiểu thứ, thời điểm và thời hạn từ câu dặn. Agent hỏi bù giờ bắt đầu hoặc thời lượng khi còn thiếu, yêu cầu Java chọn sân con trống cho cả chuỗi và hiển thị đề xuất cho app xác nhận bằng nút hoặc giọng nói.
4. Kiểm chứng lịch theo thứ, ngày hết hạn, báo giá, tranh chấp giữa đặt lẻ và đặt chuỗi, retry, thẻ agent và giao diện Flutter. Kiểm trên Web với Java và AI cục bộ.

Migration là `014_recurring_booking.sql`. Ca tích hợp `evals/integration/recurring_booking.py` dựng cơ sở dữ liệu thử, tạo đơn bằng tài khoản fixture và xóa cơ sở dữ liệu thử sau khi kết thúc. Tùy chọn `--live-agent` kiểm thêm một lượt trích lịch qua model đang cấu hình.
