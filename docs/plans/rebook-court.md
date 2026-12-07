# Đặt lại sân từ lịch sử

## Mục tiêu

Khách muốn quay lại sân từng chơi có thể mở **Lịch sử → Chi tiết đơn → Đặt lại sân**. Lịch mới bắt đầu ở ngày hiện tại theo giờ Việt Nam. Sân con lần trước đứng đầu nếu còn trong bảng giá. Các sân con khác vẫn hiện trong lưới.

## Kế hoạch và tiêu chí nghiệm thu

1. Nối nút từ đơn cũ sang màn đặt lịch với `sanId` và `fieldId`. Lịch sử vẫn mở được với dữ liệu check-in rỗng.
2. Tải bảng giá và lịch bận theo mã cơ sở. Nếu sân con cũ đã bỏ khỏi bảng giá, hiện lựa chọn tại cùng cơ sở. Khi dữ liệu trống hoặc tải lỗi, hiện trạng thái và nút thử lại phù hợp.
3. Mỗi màn đặt lịch bắt đầu với lưới chưa chọn. Đổi ngày xóa lựa chọn và tải lại lịch bận. Chỉ cho chọn ô tương lai có giá và còn trống theo dữ liệu đã tải. Khách chủ động chọn giờ, kiểm báo giá mới và xác nhận theo checkout hiện có. Màn đặt lại chỉ đọc API.
4. Kiểm luồng từ lịch sử, sân con còn hoặc mất, lỗi và thử lại, giờ bận, đổi ngày và giá hiện tại. Chạy Flutter test và analyze rồi cập nhật Web và APK.

Java tiếp tục tính giá khi ghi. Kiểm chứng lịch trên giao diện dựa vào dữ liệu lịch bận tại lần tải, xem giới hạn giao dịch trong [known-gaps](../context/known-gaps.md#luồng-đặt-sân).
