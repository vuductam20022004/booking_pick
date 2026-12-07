# Bản đồ sân, Xé vé và kết bạn

## 1. Bản đồ chi tiết sân

Flutter hiển thị địa chỉ, ảnh VietMap có vị trí và nút mở Google Maps. Java giữ khóa VietMap ở máy chủ. Địa chỉ đủ khớp được tra qua Geocode và Place. Nếu sân chỉ có tọa độ tham khảo trong danh mục, hiển thị ảnh ở mức khu vực và dẫn Google Maps bằng tên sân và địa chỉ. Nếu ảnh tải lỗi, địa chỉ và nút mở Maps vẫn dùng được.

Kiểm tra khóa với API thật, cách xử lý địa chỉ mơ hồ, tọa độ thiếu, ứng dụng nhận ảnh và đường dẫn được mã hóa đúng.

## 2. Xé vé trong Cộng đồng

Người đặt mở một kèo trên từng khung giờ tương lai trong đơn. Chọn số chỗ dành cho khách và ghi chú tùy chọn. Người khác xem, giữ hoặc trả một chỗ. Chủ kèo có thể đóng kèo. Hệ thống ngừng nhận chỗ khi đến giờ bắt đầu hoặc sân từ chối khung giờ. Người chơi tự thỏa thuận phần phí.

Kiểm tra qua JWT và SQL Server, bao gồm hai yêu cầu đồng thời tranh chỗ cuối, thử lại, trả chỗ, đóng kèo và quyền theo chủ đơn.

## 3. Kết bạn và nhắn tin

Bắt đầu triển khai sau khi hai chặng đầu qua vòng kiểm tra và review. Người dùng tìm tài khoản theo tên hiển thị, gửi lời mời, nhận hoặc từ chối. Hai người đã kết bạn có thể mở hội thoại riêng và gửi tin nhắn văn bản. Hội thoại tải tin mới khi đang mở và có thể xem tin cũ. Chỉ hai thành viên xem được tin nhắn. Dùng định danh yêu cầu khi gửi để retry không tạo tin trùng.

Kiểm tra quyền hai phía, tài khoản thứ ba, gửi đồng thời, reload và giao diện Flutter.

## Chạy thử cục bộ

- Java đọc `VIETMAP_TILE_KEY` và `VIETMAP_SEARCH_KEY`. Khi chạy từ gốc workspace hoặc thư mục `demo/`, Java có thể đọc hai thuộc tính `vietmap.tile-key` và `vietmap.search-key` trong `.harness/vietmap.properties`. File này nằm ngoài Git.
- Áp dụng migration `011_community_games.sql` và `012_friendship_messages.sql` trước khi bật API mới trên DB đích.
- Trên app mở **Chi tiết sân → Vị trí sân**, **Lịch sử → Chi tiết khung giờ → Xé vé**, hoặc **Cộng đồng → Bạn bè và tin nhắn**. Tin mới xuất hiện trong hội thoại đang mở, ứng dụng tải lịch sử khi quay lại.
- Chạy `evals/run.cmd --scope all` và chạy `flutter analyze --no-pub`, `flutter test --no-pub` trong repo Flutter. `evals/integration/court_community.py --live-map` cần JAR đã build, Python có `pyodbc`, SQL Server dev cục bộ và khóa VietMap. Script kiểm qua cơ sở dữ liệu tạm, rồi tự dọn.
