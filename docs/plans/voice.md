# Kế hoạch tương tác bằng giọng nói

## Mục tiêu

Người dùng đã đăng nhập có thể nói thay cho nhập tay, nghe câu trả lời bằng giọng tổng hợp tiếng Việt và xác nhận hoặc từ chối đề xuất đang hiển thị.

## Các bước

1. Tạo client âm thanh OpenRouter với model OpenAI và cấu hình secret qua môi trường.
2. Thêm API phiên âm, phát giọng từ văn bản và hội thoại bằng bản ghi. Luồng thoại gọi cùng orchestrator với chat chữ. Khi phát giọng lỗi, vẫn trả transcript và câu trả lời.
3. Thêm xác nhận giọng nói theo mã đề xuất đang chờ của client và câu lệnh đầy đủ. Client kiểm mã, dùng lại khóa idempotency và gọi API Java khi người dùng chấp nhận.
4. Kiểm thử hợp đồng bằng fixture. Thử cả hai model bằng câu mẫu nếu key và mạng sẵn sàng. Ghi hướng dẫn để nối mic và loa ở ứng dụng Flutter.

## Tiêu chí nghiệm thu

- Gửi ghi âm tiếng Việt nhận được transcript, câu trả lời của agent và WAV. Có thể lấy transcript riêng để sửa trước khi gửi.
- Người dùng có thể nghe lại văn bản bằng TTS. Khi TTS lỗi, nội dung chat vẫn hiển thị.
- Xác nhận giọng nói chỉ nhận cả câu khi có mã đang chờ. Câu mơ hồ hoặc phủ định không trở thành xác nhận. AI service chỉ trả quyết định cho client.
- JWT được kiểm bằng Java trước khi gọi dịch vụ âm thanh. Giới hạn kích thước audio và trả lỗi có thể xử lý. Transcript, âm thanh và hồ sơ đặt sân không ghi vào log bởi luồng mới. Dữ liệu lịch đặt cá nhân qua voice chat hiển thị riêng trên màn hình.
- Các test chat chữ, tool và proposal tiếp tục pass.
