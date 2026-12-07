# Đặt sân Pickleball

Người dùng có thể tra cứu sân, xem giá và lịch, chọn [dịch vụ đi kèm](plans/court-services.md), tạo đơn và thanh toán. Trợ lý trả lời câu hỏi, tư vấn sân, dựng đề xuất để ứng dụng xác nhận và gọi các [công cụ tra cứu trực tiếp](agent-tools.md). Người dùng đã đăng nhập có thể nói, nghe trả lời và xác nhận đề xuất đang chờ qua API [giọng nói](voice.md). Backend Java quyết định giá và ghi giao dịch. AI service xử lý hội thoại.

## Phạm vi

Trong màn đặt lịch, khách chọn thời lượng và giờ bắt đầu để tìm khung liền mạch, ưu tiên giờ sớm hoặc giá thấp. App kiểm lại lịch bận và giá khi khách chọn gợi ý. [Kế hoạch tìm giờ trống](plans/quick-slot-search.md)

Khách có thể đặt cùng sân con và giờ chơi hằng tuần trong một khoảng ngày, từ lưới giờ hoặc qua agent. Một lần xác nhận tạo toàn bộ đơn và từng buổi có mặt trong lịch sử. [Đặt sân định kỳ](plans/recurring-booking.md)

Khách có thể tra trạng thái đơn hoặc mở MoMo từ trợ lý bằng chat chữ và voice. Flutter hiện nút thanh toán sau khi Java lưu đơn và cho chọn từng buổi của lịch định kỳ. [Thanh toán từ trợ lý](plans/assistant-payment.md)

Khách xem địa chỉ và bản đồ ở chi tiết sân. Khách đã đăng nhập có thể mở kèo từ lịch của mình, tham gia kèo còn chỗ, kết bạn và nhắn tin riêng sau khi lời mời được chấp nhận. [Kế hoạch và kiểm chứng](plans/court-map-community.md)

Người chơi tìm và tham gia nhóm công khai hoặc vào nhóm riêng tư bằng lời mời đích danh. Thành viên trao đổi trong phòng chat nhóm. Trang chủ mở tìm sân, đơn sắp tới, kèo còn chỗ và cộng đồng theo phiên đăng nhập. [Kế hoạch nhóm và Trang chủ](plans/community-groups-home.md)

| Thành phần | Trách nhiệm |
|---|---|
| `demo/` | API danh mục, tài khoản, lịch đặt, báo giá, đặt sân, đánh giá, thanh toán và thông báo |
| `ai-service/` | FastAPI, LangGraph, RAG, điều phối gọi API đọc và dựng proposal |
| `app_dat_san_master/` | Client Flutter có Git riêng. [Ngữ cảnh FE](context/flutter.md) |
| Harness phát triển | Chuẩn hóa cách Codex đọc yêu cầu, sửa, chạy kiểm tra, review và bàn giao |

Mỗi nhiệm vụ phát triển cần ghi hành vi mong muốn, miền bị chạm và điều kiện nghiệm thu có thể quan sát. Dùng [mẫu nhiệm vụ](templates/task.md). Khi thay đổi hợp đồng, ghi ảnh hưởng đến bên gọi và cập nhật tài liệu miền tương ứng.

## Hoàn thành một nhiệm vụ

1. Tiêu chí nghiệm thu của nhiệm vụ có bằng chứng từ code, test hoặc kiểm tra hành vi.
2. Các kiểm tra offline của service bị chạm đã chạy. Kết quả có exit code và log. Điều kiện tích hợp chưa kiểm được nêu rõ.
3. Review phần diff của nhiệm vụ và xử lý các phát hiện khiến nghiệm thu chưa đạt.
4. Checkpoint phản ánh kết quả, hồ sơ kiểm chứng và việc còn lại. Các thay đổi có sẵn trong workspace vẫn thuộc người dùng.

Chi tiết hiện trạng xem [bản đồ API](context/feature-map.md) và [các điểm còn thiếu](context/known-gaps.md).
