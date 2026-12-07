# Trợ lý tìm sân và đặt sân

1. Nối vị trí từ nút GPS trong trợ lý vào `/chat` và `/voice/chat`. Chỉ lấy vị trí khi khách yêu cầu, dùng khoảng cách Java trả và vẫn tìm theo khu vực nếu GPS không có.
2. Thêm `court_services` từ menu Java. Mở rộng `court_availability` để gợi ý tối đa năm khung liền mạch có bảng giá, trong ngày và khoảng giờ khách hỏi. Giữ cách kiểm khung chính xác đã có.
3. Thêm `find_community_games` cho khách đã đăng nhập. Tìm kèo còn chỗ theo ngày hoặc tên sân/khu vực, trả số chỗ và ID để Flutter mở màn Xé vé hiện tại.
4. Bổ sung hồ sơ sân vào đề xuất theo `clubId` từ danh mục Java. Thẻ hiển thị ảnh, địa chỉ, sân con, giờ, thời lượng thực và tổng tiền từ quote. App gửi giá khách đã xem để Java phát hiện giá thay đổi.
5. Làm mới khung chat, thao tác nhanh và thẻ kết quả. Giữ nút mic, xác nhận qua giọng nói và xử lý quyền vị trí. Kiểm tra thẻ ở chiều rộng điện thoại, giữ đường đặt đơn qua xác nhận hiện có.

Kiểm chứng với `evals/run.cmd --scope all`, `flutter test --no-pub`, `flutter analyze --no-pub` và bản Flutter Web. Kiểm riêng GPS chữ/voice, lịch bận chạm biên, kèo hết chỗ, ảnh lỗi và giá gửi khi xác nhận.
