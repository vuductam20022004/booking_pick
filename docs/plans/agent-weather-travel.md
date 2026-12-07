# Dự báo và quãng đường trong trợ lý Đặt sân

1. Dùng tên sân để xác định cơ sở trong danh mục Java. Dùng điểm bản đồ đã xác thực khi có, hoặc ghi rõ tọa độ tham khảo của sân.
2. Thêm `court_distance`. Java chuyển GPS hoặc địa danh khách cung cấp qua VietMap, hỏi lại khi địa danh có nhiều kết quả, và lấy mét cùng thời gian từ tuyến xe máy hoặc ô tô. Nếu dịch vụ tuyến không có kết quả, dùng khoảng cách đường chim bay với nhãn tương ứng.
3. Thêm `court_weather`. Dùng WeatherAPI.com với `q=vi_do,kinh_do` để lấy dự báo theo ngày và khung giờ địa phương. Phân giải từng quận/huyện Hà Nội bằng tọa độ khu vực từ VietMap. Nêu nhiệt độ, khả năng mưa và gợi ý phù hợp. Khách có thể hỏi cả dự báo và quãng đường trong cùng lượt.
4. Đưa dự báo vào lời đáp kèm đề xuất đặt sân khi dữ liệu sẵn có. Lỗi dự báo để lại đề xuất Java đã báo giá. Chat chữ và voice dùng chung graph.
5. Kiểm thử offline GPS, địa danh, địa danh mơ hồ, mét và thời gian, dự báo theo giờ, ngày ngoài phạm vi và lỗi nguồn. Khởi động lại dịch vụ và kiểm qua bản Web bằng Qwen, Java và các nguồn dữ liệu thật.

[VietMap Route](https://maps.vietmap.vn/docs/map-api/route-version/route-v4/) · [WeatherAPI.com](https://www.weatherapi.com/docs/)
