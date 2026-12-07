# Bản đồ đường phố và giao diện nhắn tin

## Bản đồ sân

1. Mở thêm **Đường phố** trong phần **Vị trí sân**. Đổi lớp giữ tâm và mức zoom hiện tại. Cả hai lớp dùng chung thao tác kéo, chụm, cuộn và nút về khu vực sân.
2. Dùng tile đường phố VietMap đã kiểm trên thực tế qua Java. API nhận `layer=street` hoặc `layer=satellite` và mặc định dùng vệ tinh. Cache phân biệt nguồn và hệ tọa độ tile. Khóa vẫn ở Java.
3. Kiểm đúng ảnh từng lớp, cùng tọa độ cho hai ảnh khác nội dung, giới hạn zoom và vùng, ghim hoặc nhãn tham khảo, thử lại và đổi lớp khi đang zoom.

## Nhắn tin

1. Làm mới chat bạn bè và chat nhóm theo giao diện chung. Tiêu đề nhận diện người hoặc nhóm, có mốc ngày, giờ gửi gọn và màu phân biệt hai phía.
2. Ô soạn hiển thị trạng thái gửi và lỗi thử lại. Tin dài có thể cuộn và chọn văn bản. Tải tin cũ và menu ẩn tin của chủ nhóm nằm trong giao diện mới.
3. Kiểm layout mobile, tin Unicode, phân ngày, ẩn tin, tải cũ, polling và UUID khi thử gửi lại. Đóng gói Web và Android sau khi kiểm Flutter, harness và API thật.

[Tài liệu API lớp bản đồ VietMap](https://maps.vietmap.vn/docs/vi/map-api/tilemap/) · [Trang sản phẩm Tilemap VietMap](https://maps.vietmap.vn/web/tilemap)
