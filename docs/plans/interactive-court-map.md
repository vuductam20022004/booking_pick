# Bản đồ tương tác trong chi tiết sân

## Mục tiêu

Thay ảnh tĩnh ở phần **Vị trí sân** bằng bản đồ có thể kéo, chụm, phóng to và thu nhỏ. Hai nút **+** và **−** cũng thao tác được bằng chuột hoặc chạm. Nút đưa về khu vực sân giúp quay lại sau khi kéo. Địa chỉ và **Mở Google Maps** vẫn là điểm vào chỉ đường.

## Các chặng

1. Java cung cấp tâm bản đồ và mức xác minh cho sân. Dùng lại Geocode và Place khi khớp địa chỉ. Tọa độ gần đúng chỉ mở bản đồ khu vực và hiển thị nhãn **Khu vực tham khảo**.
2. Java tải tile ảnh vệ tinh VietMap trong phạm vi quanh sân và theo giới hạn zoom. Flutter tải dữ liệu theo ô, vẽ ghim khi địa chỉ được xác minh và hiển thị nguồn ảnh. Khóa được giữ ở Java. Khi tile lỗi, app có thể thử lại hoặc xem ảnh tĩnh.
3. Tạo điểm vào Flutter Web và phục vụ bản xem trước trên localhost. Gateway cục bộ chuyển tiếp các request Java và AI để giao diện và tile dùng cùng origin với ứng dụng.
4. Kiểm API thật, thao tác kéo/zoom, sân thiếu tọa độ, lỗi kết nối và mở chỉ đường. Build APK và Web. Mở bản web trên trình duyệt và cập nhật bản Android trên emulator.

[Tile ảnh vệ tinh VietMap](https://maps.vietmap.vn/docs/vi/map-api/tilemap/) · [Tile Layer Flutter Map](https://docs.fleaflet.dev/v7/layers/tile-layer)
