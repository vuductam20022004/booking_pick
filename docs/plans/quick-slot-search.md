# Tìm giờ trống nhanh trong lịch đặt sân

## Mục tiêu

Khách đang đặt sân có thể tìm một khung chơi liền mạch bằng bộ lọc thời lượng và giờ bắt đầu. Điểm vào **Tìm giờ trống** dùng chung cho đặt từ chi tiết sân và đặt lại từ lịch sử.

## Kế hoạch và tiêu chí nghiệm thu

1. Dùng cùng điều kiện với lưới chọn giờ. Mỗi gợi ý gồm 1–4 ô 30 phút liên tiếp trên cùng sân con, sau giờ hiện tại theo múi giờ Việt Nam, có giá và còn trống theo lịch đã tải. Tổng dự kiến cộng giá của từng ô, kể cả khi qua ranh giới giá.
2. Hiện bộ lọc thời lượng, giờ bắt đầu sớm nhất và thứ tự **Sớm nhất** hoặc **Giá thấp nhất**. Hiện tối đa sáu mốc bắt đầu khác nhau. Với cùng mốc giờ, chọn sân con có giá tốt nhất. Khi giá bằng nhau, dùng thứ tự sân trên lưới.
3. Khi khách chọn gợi ý, tải lại giá và lịch bận từ Java theo ngày đang xem. Nếu khung vẫn mở, nạp đủ ô và mở thông tin đặt sân với giá mới. Nếu lịch thay đổi, thông báo và để khách chọn lại. Thanh toán tiếp tục lấy báo giá chính thức và thực hiện theo luồng xác nhận hiện có.
4. Kiểm gợi ý theo giờ, giá, ô đã có người đặt, thời lượng, lịch đổi trước khi chọn, trạng thái rỗng và đường đi đến thông tin đơn. Chạy bộ kiểm Flutter và harness, đối chiếu API Java đang chạy, đóng gói Web và APK.

Gợi ý phản ánh dữ liệu lịch tại lần đọc. Kiểm trùng khi ghi đơn là phần riêng trong [giới hạn đã biết](../context/known-gaps.md#luồng-đặt-sân).
