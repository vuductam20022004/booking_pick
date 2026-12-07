# Công cụ của trợ lý Đặt sân

Trợ lý có thể tra cứu trực tiếp backend qua `POST /chat`. Model chọn một công cụ và trích tham số. Python kiểm dữ liệu theo schema, gọi phương thức Java định sẵn và dựng câu trả lời tiếng Việt.

| Tool | Câu chat ví dụ | Nguồn dữ liệu |
|---|---|---|
| `find_courts` | “Tìm sân pickleball ở Cầu Giấy” hoặc “Tìm sân gần tôi” kèm vị trí | `GET /api/sans`. Tìm theo tên hoặc địa chỉ, xếp gần theo khoảng cách Java trả |
| `court_prices` | “Cho mình xem bảng giá Sân Pickleball Cầu Giấy” | `GET /api/fields/{clubId}/prices`. Hiển thị giá theo ô 30 phút |
| `court_reviews` | “Người chơi đánh giá sân Cầu Giấy thế nào?” | `GET /api/reviews/{sanId}`. Hiển thị điểm và một số nhận xét |
| `court_availability` | “Kiểm tra sân Cầu Giấy còn trống từ 19h mai trong 1 tiếng không?” hoặc “Gợi ý khung 90 phút tối mai tại sân Cầu Giấy” | Bảng giá để liệt kê sân con và `GET /api/bookings/booked-fields` để đối chiếu lịch |
| `my_bookings` | “Cho mình xem lịch đặt sắp tới” | `GET /api/bookings/booked-user`. Java lấy tài khoản từ JWT |
| `booking_payment` | “Thanh toán đơn 123” hoặc “Đơn vừa đặt đã thanh toán chưa?” | `GET /api/payment/bookings/{bookingId}`. Java xác nhận chủ đơn và đọc trạng thái giao dịch đã lưu |
| `court_services` | “Sân Cầu Giấy có nước uống và thuê vợt không?” | `GET /api/sans/{clubId}/services`. Hiển thị tên, đơn vị và đơn giá đang niêm yết |
| `find_community_games` | “Tìm kèo Xé vé còn chỗ ở Cầu Giấy ngày mai” | `GET /api/community/games?available=true`. Java dùng JWT và lọc kèo còn chỗ |
| `court_distance` | “Từ quận Ba Đình đến sân Cầu Giấy đi xe máy bao xa?” | Java `POST /api/sans/{clubId}/trip-estimate` dùng VietMap Place và Route. Khi thiếu tuyến đường, Java tính khoảng cách đường chim bay |
| `court_weather` | “Quận Ba Đình tối mai lúc 19h có mưa không?” hoặc “Thời tiết sân Cầu Giấy tối mai thế nào, đi từ nhà tôi bao xa?” | VietMap và danh mục Java xác định tọa độ. WeatherAPI.com dự báo theo tọa độ và khung giờ địa phương |

Khi có nhiều sân phù hợp, trợ lý đưa danh sách để người dùng chọn. Kiểm lịch trống xét ngày, giờ mở cửa nếu đọc được, và giao khoảng thời gian qua planner. Kết quả chỉ phản ánh lịch ở thời điểm tra cứu. Giá cuối của đề xuất vẫn lấy từ quote.

Khi thiếu `time_start`, `court_availability` gợi ý tối đa năm khoảng giờ liền mạch. Có thể giới hạn bằng cặp `window_start` và `window_end` cùng ngày. Mỗi ô 30 phút được đối chiếu với bảng giá và lịch bận. `find_community_games` lọc theo ngày và tên sân hoặc địa chỉ trên tối đa ba trang của Java, dừng sớm khi đủ năm kèo. Phản hồi `tool.games` chứa ID, sân, địa chỉ, ngày, giờ và số chỗ còn lại để Flutter mở chi tiết kèo.

## Hợp đồng HTTP

Các lượt tra cứu trả `intent: "advisory"` để client tiếp tục dùng nhãn hiện có. `answer` chứa nội dung hiển thị, `proposal` là `null`, và trường `tool` mô tả kết quả của công cụ. FAQ, tư vấn RAG và booking giữ cấu trúc phản hồi cũ. Nếu model chưa chọn được công cụ hợp lệ, trợ lý hỏi lại và bỏ trường `tool`.

```json
{
  "answer": "Mình tìm thấy 1 sân, hiển thị 1 sân:\n- Sân Pickleball Cầu Giấy · Cầu Giấy, Hà Nội · 1.4 km",
  "intent": "advisory",
  "proposal": null,
  "sources": [],
  "tool": {"name": "find_courts", "status": "ok"}
}
```

Trạng thái gồm `ok`, `clarification`, `auth_required` và `unavailable`. Tìm gần cần cặp `lat` và `lng` hợp lệ từ client. `radius_km` là tùy chọn. Flutter gửi vị trí cho chat chữ và voice sau khi khách bấm chia sẻ. Khi thiếu tọa độ, trợ lý có thể tìm theo khu vực đã nêu hoặc hỏi thêm vị trí.

```json
{
  "message": "Tìm sân gần tôi",
  "location": {"lat": 21.03, "lng": 105.79, "radius_km": 4}
}
```

Lịch cá nhân cần header `Authorization: Bearer <token>`. AI chuyển token cho endpoint lịch của chính người dùng. Phản hồi lịch trình bày ngày, giờ, tên sân, sân con và mã đơn nếu có. Server đặt `Cache-Control: private, no-store` và lược bỏ lời đáp lịch cá nhân được client gửi lại nguyên văn trong history trước khi dựng prompt. Tọa độ và payload kết quả Java không được đưa trực tiếp vào prompt.

`tool.payment` có `booking_id`, `booking_date`, `amount` (VND), `status` (`UNPAID`, `PENDING`, `PAID`, `FAILED`) và `momo_available`. Chat chữ và voice dùng chung thẻ. AI lấy trạng thái đã lưu từ Java và yêu cầu khách nêu mã đơn khi tham chiếu chưa rõ. Flutter có thể làm mới giao dịch đang chờ và gọi create sau khi khách bấm MoMo. Mã giao dịch, URL cổng thanh toán và thông tin tra cứu bỏ khỏi prompt lượt tiếp theo. [Luồng thanh toán](plans/assistant-payment.md)

Nhánh đặt sân bổ sung `proposal.court` khi danh mục Java có thông tin cùng `clubId`. Trường này có thể chứa `address`, `openHours`, `amenities` và `imageUrl`. Flutter hiển thị ảnh và báo giá trên thẻ xác nhận, lấy thời lượng từ các ô 30 phút và gửi `expectedTotalPrice` cho Java khi tạo đơn.

Yêu cầu lặp hằng tuần dùng nhánh booking. Agent rút thứ trong tuần, giờ, thời lượng và ngày kết thúc hoặc số tuần/tháng. Java báo giá qua `POST /api/bookings/recurring/quote`. Chuỗi còn chỗ trả `proposal.recurring` với ngày từng buổi và `quoteCode`. Khi khách xác nhận bằng nút hoặc giọng nói, Flutter gửi `POST /api/bookings/recurring` với mã báo giá và `Idempotency-Key`.

`court_distance` dùng GPS khi khách bật vị trí hoặc `origin_query` khi khách chỉ định địa điểm xuất phát. Có thể chọn `motorcycle` hoặc `car`. VietMap trả mét và thời gian ước tính theo tuyến. Khi điểm xuất phát là cả một quận, khoảng cách tính từ tọa độ đại diện của quận. Khi địa danh mơ hồ, agent đưa tối đa ba kết quả để hỏi lại. Thiếu tuyến chỉ hiển thị khoảng cách đường chim bay.

`court_weather` dùng `club_name`, `area_query` hoặc GPS. Java phân giải tên quận/huyện Hà Nội qua `POST /api/sans/weather-location`. AI dùng `q=vi_do,kinh_do` với WeatherAPI.com và đối chiếu `date`, `time_start`, `duration_minutes` ở giờ địa phương. `include_travel` cho phép hỏi cả dự báo và đường đi tới sân trong một lượt. `WEATHERAPI_KEY` đặt trong môi trường AI service. Nhánh đặt sân có thể bổ sung dự báo vào `answer` sau báo giá, nguồn dự báo gián đoạn vẫn trả thẻ đề xuất.

## Mở rộng

Thêm schema vào `app/tools/schema.py`, xử lý trong module tool tương ứng, khai báo cách chọn ở `graph/prompts.py` và thêm đường chạy trong `make_tools`. Tool viết dữ liệu cần thiết kế riêng về quyền và xác nhận. Tạo đơn và thanh toán tiếp tục đi qua ứng dụng và Java.

Chạy `./evals/run.cmd --scope ai` từ gốc repo. Các test tool dùng FastAPI, LangGraph và Java HTTP client với fixture. Xem [kế hoạch và tiêu chí nghiệm thu](plans/agent-tools.md).
