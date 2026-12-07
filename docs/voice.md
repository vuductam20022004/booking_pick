# Tương tác giọng nói với trợ lý Đặt sân

App gửi một bản ghi cho AI service. OpenRouter phiên âm tiếng Việt, orchestrator hiện có xử lý transcript, rồi GPT Audio Mini đọc câu trả lời. Server đóng gói audio thành WAV. Các route thoại cần JWT khách hàng hợp lệ. Java xác thực token qua `GET /api/users/profile` trước khi gọi OpenRouter.

```mermaid
flowchart LR
    F["Flutter: ghi một lượt"] --> V["POST /voice/chat"]
    V --> J["Java: kiểm phiên"]
    J --> S["OpenRouter: STT"]
    S --> C{"App có proposal đang chờ?"}
    C -->|"Có"| D["Nhận diện câu xác nhận / từ chối"]
    C -->|"Chưa"| A["LangGraph: FAQ, tư vấn, booking, tools"]
    D --> T["OpenRouter: TTS"]
    A --> T
    T --> R["Transcript + reply + WAV + quyết định nếu có"]
```

## Cấu hình

Chat chữ và voice dùng chung `OPENROUTER_API_KEY` và cùng gọi `run_chat` để xử lý hội thoại. Voice phiên âm trước bước này và đọc câu trả lời sau đó. Đặt khóa trong môi trường chạy AI service. Cấu hình mặc định:

| Biến | Giá trị mặc định |
|---|---|
| `LLM_PROVIDER` | `openrouter` |
| `OPENROUTER_CHAT_MODEL` | `openai/gpt-4.1-mini` |
| `VOICE_STT_MODEL` | `openai/gpt-4o-mini-transcribe` |
| `VOICE_TTS_MODEL` | `openai/gpt-audio-mini` |
| `VOICE_NAME` | `alloy` |
| `VOICE_TIMEOUT_SECONDS` | `25` |

OpenRouter nhận bản ghi base64 ở `/audio/transcriptions`. GPT Audio Mini đọc qua `/chat/completions` với audio stream PCM16. AI service chuyển audio sang WAV trước khi trả cho app. Ngày 24/11/2026, OpenRouter trả 400 cho model OpenAI TTS chuyên dụng cũ và danh mục speech không liệt kê model đó. `/healthz` có cờ `voice_configured` báo hiện diện của khóa. [STT model](https://openrouter.ai/openai/gpt-4o-mini-transcribe) · [OpenRouter audio output](https://openrouter.ai/docs/guides/overview/multimodal/audio).

Voice kiểm transcript mà model trả kèm audio theo từ và chuẩn Unicode, bỏ khác biệt dấu câu và viết hoa. Nếu model thêm lời, đọc khác nội dung hoặc stream chưa kết thúc, app vẫn nhận câu trả lời chữ và trạng thái audio `unavailable`. Với speech riêng, mã lỗi đọc khác là `speech_readback_mismatch`.

## API cho Flutter

Mỗi request gửi `Authorization: Bearer <JWT khách hàng>` và `Content-Type: application/json`. Các response thoại dùng `Cache-Control: private, no-store`.

| Route | Request | Response |
|---|---|---|
| `POST /voice/transcribe` | `audio_format`, `audio_base64` | `{"transcript":"…"}`. Dùng khi khách muốn sửa câu trước khi gửi |
| `POST /voice/chat` | Bản ghi và tùy chọn `history`, `location`, `speak`, `pending_confirmation_id` | `transcript`, `reply` theo cấu trúc `/chat`, `audio_status`, `audio` và `confirmation` |
| `POST /voice/speech` | `{"text":"…"}` | Bytes WAV, content type `audio/wav`. Dùng để đọc câu trả lời chữ hoặc phát lại theo yêu cầu |

Gửi `wav`, `mp3`, `m4a` hoặc `webm` với header file tương ứng. Bản ghi gốc tối đa 2 MiB. `text` khi gọi speech riêng tối đa 1.800 ký tự.

```json
{
  "audio_format": "m4a",
  "audio_base64": "<base64 của bytes bản ghi>",
  "history": [{"role": "user", "content": "Tôi chơi ở Cầu Giấy"}],
  "speak": true
}
```

`audio` là `{"format":"wav","data":"<base64>"}` khi `audio_status` là `ok`. Decode base64 thành bytes trước khi đưa vào audio player. `unavailable` nghĩa là đã có transcript và câu trả lời, còn TTS lỗi. `skipped` dùng khi đặt `speak:false` hoặc nội dung rỗng. Với kết quả lịch đặt cá nhân, voice chat chỉ đọc thông báo chung và giữ các chi tiết trên màn hình. Chỉ gửi văn bản sang `/voice/speech` khi người dùng chọn nghe nội dung đó. Giao diện cần cho người dùng biết giọng do AI tạo. [Hướng dẫn TTS của OpenAI](https://developers.openai.com/api/docs/guides/text-to-speech).

Lỗi cần xử lý trên app gồm 401 phiên đăng nhập không hợp lệ, 413 ghi âm quá lớn, 422 dữ liệu sai hoặc không nhận được lời, và 502–504 khi hạ tầng Voice chưa sẵn sàng. Body lỗi trả mã ngắn trong `detail`.

## Xác nhận bằng giọng nói

1. Khi nhận `reply.proposal` từ voice hoặc text chat, app hiển thị sân, giờ, ngày, giá trên thẻ. Audio trả lời voice có hướng dẫn câu lệnh.
2. Khi khách chọn **Xác nhận bằng giọng nói** trên thẻ, app dừng loa rồi ghi âm. App gắn UUID cho lượt xác nhận của thẻ và gửi làm `pending_confirmation_id`. Mic cạnh ô nhập dành cho lượt chat bình thường.
3. Với lời “xác nhận đặt sân”, kết quả là `confirmation: {"id":"<UUID>","decision":"accepted"}`. “Không đặt sân” cho `declined`. Câu mơ hồ cho `unclear`. Chỉ phản hồi trạng thái khi ID khớp thẻ đang chờ và tài khoản chưa đổi.
4. Với `accepted`, Flutter dùng cùng hàm xác nhận của nút bấm, cùng proposal và một `Idempotency-Key` cho các lần retry. Flutter chỉ thông báo đặt thành công khi Java trả đơn. Với `declined`, Flutter đóng thẻ. Với `unclear`, hiển thị bản phiên âm và giữ các nút xác nhận/từ chối.

UUID ở đây dùng để đối chiếu với thẻ trong app. Backend thoại trả quyết định từ bản phiên âm và không ghi đơn. Nghiệp vụ tạo đơn và thanh toán nằm ở Java như luồng bấm nút.

Câu nói như “Kiểm tra thanh toán đơn 123” đi qua tool `booking_payment`. Trong `reply.tool.payment`, app nhận cùng dữ liệu thẻ như chat chữ. TTS báo khách xem thông tin trong cuộc trò chuyện. Khách bấm nút trên thẻ để mở MoMo sau khi xem mã đơn. [Kế hoạch thanh toán](plans/assistant-payment.md)

Với đề xuất định kỳ, UUID vẫn gắn với thẻ đang chờ. Sau khi đối chiếu quyết định xác nhận, Flutter gửi cả chuỗi qua `POST /api/bookings/recurring` kèm mã báo giá và `Idempotency-Key`.

## Kiểm chứng

Chạy `./evals/run.cmd --scope ai` từ gốc repo để kiểm fixture. Trong `ai-service`, dùng lệnh sau để kiểm TTS rồi STT trên cùng một mẫu tiếng Việt tổng hợp. Script chỉ in số byte và transcript mẫu. Thêm `--prompt-key` nếu muốn nhập ẩn một khóa riêng cho lần chạy.

```powershell
.\.venv\Scripts\python.exe -B -X utf8 .\scripts\check_voice.py
```

App Flutter nằm trong `app_dat_san_master/`. Nút mic ở cạnh ô nhập trong **Trợ lý đặt sân**. Bấm mic để ghi, bấm dừng để gửi và đọc phiên âm ngay trong cùng lịch sử chat. Flutter phát WAV phản hồi khi có audio. Bản ghi tối đa 30 giây và có nút hủy. Android cần API 23 trở lên cho plugin ghi âm. [Ngữ cảnh frontend](context/flutter.md)
