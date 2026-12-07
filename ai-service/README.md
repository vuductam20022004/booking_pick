# AI service — đặt sân pickleball

Backend Python riêng cho AI agent (hỏi đáp + tư vấn sân + đặt sân tự động).
Tách khỏi backend Java: vòng đời phát hành khác nhau, và hệ sinh thái RAG
nằm ở Python.

Chat mặc định dùng GPT-4.1 Mini qua OpenRouter. Chat và voice dùng chung
`OPENROUTER_API_KEY` và cùng luồng xử lý hội thoại. [Cấu hình voice](../docs/voice.md).
Kết quả truy hồi và các đợt thử model trước được ghi trong `eval/REPORT.md`.

## Cần có

- Docker (chạy Qdrant)
- Python 3.14 (đã kiểm trên 3.14.4)
- ODBC Driver 17 for SQL Server — để đọc hồ sơ sân từ CSDL `appDatSan`
- Backend Java chạy ở `localhost:8080` (agent hỏi giá qua đó)

## Cài đặt

```bash
cd D:\demo\ai-service
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
copy .env.example .env          # rồi điền MSSQL_PASSWORD và OPENROUTER_API_KEY
docker compose up -d            # Qdrant ở http://localhost:6333/dashboard
.venv\Scripts\python.exe -m app.ingest.run_ingest
```

## Chạy

```bash
# Kiểm tra gọi được model chưa (nhanh, không cần Qdrant)
.venv\Scripts\python.exe scripts\check_llm.py

# API
.venv\Scripts\python.exe -m uvicorn app.api.main:app --port 8000
# http://localhost:8000/docs

# Kiểm thử (không cần API key, không cần Qdrant)
.venv\Scripts\python.exe -m pytest tests -q

# Đo chất lượng truy hồi (bằng số, không gọi LLM)
.venv\Scripts\python.exe eval\run_eval.py --show-misses

# Chạy một loạt câu hỏi thật qua API rồi ĐỌC bằng mắt
.venv\Scripts\python.exe scripts\smoke_chat.py --token <JWT>
```

Thử nhanh:

```bash
curl -X POST http://localhost:8000/chat -H "Content-Type: application/json" -d "{\"message\":\"san mo cua tu may gio\"}"
```

## Kiến trúc

```
START -> router -> { faq | advisory | booking | tools } -> END
```

```
app/
  config.py        # đọc .env
  textnorm.py      # bỏ dấu tiếng Việt — xem REPORT, đây là chỗ quyết định điểm số
  embeddings.py    # bọc fastembed: tiền tố e5, chế độ chuẩn hoá, tên collection
  vectorstore.py   # Qdrant: tạo collection, nạp, tìm kiếm
  retrieval.py     # một kho vector dùng chung cho cả tiến trình
  ingest/          # FAQ (yaml) + hồ sơ sân (SQL Server) -> tài liệu
  llm/
    base.py          # Message, LLMError, giao diện chung
    openai_compat.py # một client cho Qwen, OpenRouter và Gemini
    fake.py          # bản giả, để chạy và kiểm thử khi chưa có API key
    factory.py       # Qwen/OpenRouter trước, Gemini dự phòng
  booking/planner.py # cắt ô 30 phút, kiểm giờ mở cửa, tìm sân trống
  clients/booking_api.py # gọi backend Java — CHỈ ĐỌC
  tools/           # schema và xử lý các công cụ tra cứu Java
  graph/           # prompts, nodes, build
  api/main.py      # FastAPI: POST /chat
scripts/           # check_llm.py, smoke_chat.py — chạy tay
tests/             # kiểm graph, planner và tool qua API với fixture
```

## Ba quyết định đáng giải thích

**Agent không có quyền đặt sân.** `clients/booking_api.py` chỉ đọc: hỏi giá,
hỏi khung giờ đã bán. Khi đủ thông tin, `/chat` trả về `proposal`; app Flutter
vẽ thẻ xác nhận, người dùng bấm thì **app** gọi `POST /api/bookings` như mọi
khi, kèm khoá chống trùng. Một câu chat không bao giờ tự tạo được đơn, và hệ
thống vẫn chỉ có một đường tạo đơn duy nhất.

**LLM đọc ý định, Python làm phép tính.** Model chỉ nói "mai 7 giờ tối, 2
tiếng"; việc đổi ra ngày tháng, cắt ô 30 phút, kiểm giờ mở cửa và tìm sân
trống nằm trong `booking/planner.py`, có 26 bài kiểm thử. Model đoán sai thì
cùng lắm là một câu hỏi lại; nếu để model tự tính giờ, nó sẽ sai một cách rất
tự tin.

**Giá luôn lấy từ server.** Agent không tự cộng tiền từ bảng giá — nó gọi
`POST /api/bookings/quote`, đúng endpoint mà app dùng. Một công thức giá, một
chỗ sửa.

## Ba điều dễ vấp

**Model suy luận có thể trả về câu rỗng.** `qwen3.7-flash` tiêu hết
`max_tokens` vào phần nghĩ rồi để `content = null`, mà HTTP vẫn 200. Vì
vậy suy luận bị **tắt mặc định** (`OPENROUTER_REASONING=off`) và client
ném lỗi thay vì trả chuỗi rỗng. Chi tiết trong `eval/REPORT.md`.

**Đổi model hoặc đổi chế độ chuẩn hoá thì phải nạp lại.** Tên collection có
kèm model, số chiều và chế độ chuẩn hoá
(`datsan_faq__multilingual_e5_large_1024_fold`) nên không ghi đè nhầm nhau —
nhưng tìm kiếm trên collection chưa nạp sẽ lỗi.

**Chuẩn hoá chỉ áp dụng lúc nhúng.** Văn bản lưu trong payload vẫn còn dấu,
nên câu trả lời đưa cho LLM vẫn là tiếng Việt đầy đủ.

## Phía app Flutter

Voice API hỗ trợ phiên âm riêng, chat từ bản ghi và trả WAV, đọc văn bản riêng và xác nhận một đề xuất đang chờ bằng câu nói. Dùng key OpenRouter qua môi trường server. Xem [cấu hình và hợp đồng Flutter](../docs/voice.md).

Nhánh tools thêm tìm sân, bảng giá, đánh giá, kiểm lịch trống và lịch đặt cá nhân. Câu trả lời hiển thị qua `answer`. Client có thể đọc thêm `tool` và truyền `location` để tìm theo khoảng cách. Xem [hợp đồng và câu lệnh mẫu](../docs/agent-tools.md).

Widget trợ lý nằm ở `lib/features/assistant/` trong dự án
`app_dat_san_master`. Nút tròn góc dưới bên phải mở khung chat; khi
`/chat` trả về `proposal`, app vẽ thẻ xác nhận và chỉ tạo đơn khi người
dùng bấm nút — AI service không tạo đơn.

## Chưa làm

- Bộ đo chất lượng câu trả lời. Hiện mới đo được khâu truy hồi bằng số;
  `scripts/smoke_chat.py` chỉ in ra cho người đọc, không chấm điểm.
- Trả lời theo dòng (streaming) — hiện mỗi câu mất 3-5 giây và người dùng
  phải chờ trắng màn hình.
