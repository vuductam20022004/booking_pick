# Kế hoạch thêm công cụ tra cứu cho trợ lý

Ngày 23/11/2026. Mục tiêu là để người dùng chat có thể tra cứu dữ liệu đang có trong backend ngoài luồng FAQ, tư vấn và đề xuất đặt sân.

1. Thêm một nhánh tools vào LangGraph. Model chọn đúng một công cụ và trích tham số. Python kiểm schema trước khi thực thi.
2. Nối năm tool với API Java hiện có. Tìm sân theo tên hoặc khu vực, tìm gần vị trí nếu client gửi tọa độ, xem bảng giá, đọc đánh giá, kiểm lịch trống và xem lịch đặt cá nhân. Tách tra lịch trống khỏi hành vi dựng proposal.
3. Dựng câu trả lời tiếng Việt từ dữ liệu API. Giữ `answer`, `intent`, `proposal` và `sources` cho client hiện tại. Thêm metadata `tool` khi dùng nhánh mới.
4. Kiểm qua FastAPI, graph và HTTP client với dữ liệu giả. Cập nhật tài liệu API và ngữ cảnh bàn giao.

Tiêu chí nghiệm thu:

- Có ví dụ chạy được cho mỗi tool. Tìm gần dùng tọa độ cấu trúc do client gửi. Câu hỏi mơ hồ về tên sân nhận yêu cầu chọn lại.
- Kiểm tra lịch dùng lịch bận của Java và cùng quy tắc 30 phút với planner. Kết quả tra cứu có `proposal: null`.
- Lịch cá nhân cần token. Java xác định tài khoản từ token. Câu trả lời chỉ chứa kết quả đã lọc, và các lượt replay nguyên văn của kết quả này được lược bỏ khi dựng prompt.
- Schema từ chối tên công cụ hoặc tham số ngoài danh sách. Lỗi Java trả trạng thái dễ hiểu. Test FAQ, tư vấn và tạo proposal hiện có tiếp tục pass.

Phạm vi ship là source trong repo và kiểm chứng offline. Tích hợp Flutter và kiểm model/Java live phụ thuộc môi trường triển khai. Tools phiên bản này dùng endpoint đọc. Cổng thanh toán hiện có thể cập nhật trạng thái và phát thông báo trong lúc truy vấn, nên nằm ngoài luồng này.
