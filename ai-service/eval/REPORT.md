# Báo cáo đo truy hồi (Phase 1)

Đo bằng `eval/run_eval.py` trên 41 câu hỏi trong `eval/questions.yaml`
(27 câu FAQ + 14 câu hỏi về sân). **Không có LLM nào tham gia** — bài đo này
chỉ trả lời một câu: kho vector có mang đúng ngữ liệu về hay không.

Chạy lại:

```bash
python eval/run_eval.py --model <model> --normalize <none|augment|fold> --ingest --save
```

## Kết quả

| Model | Chuẩn hoá | recall@1 | recall@3 | **recall@5** | MRR |
|---|---|---|---|---|---|
| paraphrase-multilingual-MiniLM-L12-v2 (384d) | none | 0.46 | 0.76 | 0.78 | 0.587 |
| paraphrase-multilingual-MiniLM-L12-v2 | augment | 0.54 | 0.83 | 0.88 | 0.665 |
| paraphrase-multilingual-MiniLM-L12-v2 | fold | 0.37 | 0.63 | 0.78 | 0.515 |
| multilingual-e5-large (1024d) | none | 0.63 | 0.76 | 0.80 | 0.695 |
| multilingual-e5-large | augment | 0.63 | 0.78 | 0.90 | 0.726 |
| **multilingual-e5-large** | **fold** | **0.73** | **0.88** | **1.00** | **0.829** |

Cấu hình đang dùng: `EMBEDDING_MODEL=intfloat/multilingual-e5-large`,
`TEXT_NORMALIZE=fold`.

## Điều quan trọng nhất học được

**Tiếng Việt không dấu là nút thắt, không phải sức mạnh của model.**

Ở lần đo đầu tiên (`none`), MiniLM trượt 9 câu. Cả 9 câu đều là câu gõ
**không dấu** — mọi câu có dấu đều trúng. Đổi sang e5-large, một model lớn
gấp 10 lần, recall@5 chỉ nhích từ 0.78 lên 0.80 và *vẫn* trượt đúng kiểu câu
đó. Đây là lý do phải đo trước khi viết LLM: nếu cứ thế đắp model to hơn thì
tốn gấp 10 lần tài nguyên để đổi lấy 2 điểm phần trăm, mà lỗi thật vẫn còn
nguyên.

Nguyên nhân thật: trong không gian vector, "mo cua" và "mở cửa" là hai thứ
khác nhau. Phải xử lý ở tầng văn bản, nên có `app/textnorm.py` với ba chế độ:

- `none` — để nguyên.
- `augment` — tài liệu mang thêm một bản không dấu, câu hỏi giữ nguyên.
- `fold` — bỏ dấu **cả hai phía** trước khi nhúng.

`fold` thắng với e5-large (recall@5 1.00) nhưng lại *làm tệ đi* với MiniLM
(0.78 → 0.78, riêng FAQ recall@1 tụt 0.56 → 0.26): model nhỏ dựa vào dấu để
phân biệt nghĩa, bỏ dấu là nó mất chỗ bám. e5-large thì đủ mạnh để đọc tiếng
Việt không dấu theo ngữ cảnh. **Chuẩn hoá và model phải chọn cùng nhau**, đo
riêng từng cái sẽ ra kết luận sai.

Lưu ý khi đọc payload: chỉ *lúc nhúng* mới bỏ dấu. Văn bản lưu trong Qdrant
vẫn còn nguyên dấu, nên phần trả lời đưa cho LLM vẫn là tiếng Việt đầy đủ.

## Còn yếu ở đâu

recall@5 = 1.00 nghĩa là đưa top-5 cho LLM thì **luôn** có tài liệu đúng
trong đó — đạt yêu cầu cho nhánh RAG. Nhưng recall@1 chỉ 0.73, nên **không
được** chỉ lấy tài liệu đầu bảng.

11 câu không đúng top-1, chia làm hai nhóm:

1. **Câu hỏi gián tiếp** — "để xe máy ở đâu" (hạng 2), "muốn chấm sao cho
   sân" (hạng 5), "sao buổi tối lại đắt hơn" (hạng 5). Người dùng không dùng
   từ khoá có trong tài liệu. Thêm `variants` vào `data/faq.yaml` là cách rẻ
   nhất để kéo lên.
2. **Phân biệt sân theo tiện ích** — "sân nào có nhà vệ sinh" ra san:2 trước
   san:3. Bốn hồ sơ sân viết na ná nhau, khác nhau vài từ trong trường
   `tienIch`, nên vector gần nhau. Chỗ này nên lọc bằng payload (`amenities`)
   chứ không chỉ dựa vào vector.

## Giới hạn của bài đo

- 41 câu là ít. Con số 1.00 nói kho vector đủ dùng cho tập này, không phải
  cho mọi câu hỏi thật.
- FAQ và câu hỏi đo đều do cùng một người viết, nên có thiên lệch tác giả.
  Nên thay dần bằng câu hỏi có thật của người dùng khi app chạy.
- Chỉ có 4 sân trong CSDL. Top-5 trên 4 tài liệu thì recall@5 gần như hiển
  nhiên đạt 1.00 — **cột đáng tin cho `san_profile` là recall@1 (0.71)**, và
  chỉ số này sẽ tụt khi số sân tăng lên. Phải đo lại khi dữ liệu nhiều hơn.


---

# Phụ lục — chạy với model thật (Phase 2)

Model: `qwen/qwen3.7-flash` qua OpenRouter.

## Cái bẫy: model suy luận trả về câu rỗng

Lần gọi đầu tiên trả về HTTP 200 nhưng `content` là `null`:

```json
{"finish_reason": "length",
 "message": {"content": null, "reasoning": "We need to answer: ..."},
 "usage": {"completion_tokens_details": {"reasoning_tokens": 64}}}
```

`qwen3.7-flash` là model suy luận. Toàn bộ `max_tokens` bị tiêu vào phần
nghĩ, không còn chỗ cho câu trả lời. Nguy hiểm ở chỗ **nó trông như thành
công**: HTTP 200, không ngoại lệ nào, chỉ là chuỗi rỗng.

Hai chỗ đã sửa:

1. `OpenAICompatProvider` **ném `LLMError` khi `content` rỗng**, kèm
   `finish_reason` và `reasoning_tokens` trong thông báo. Trả `""` âm thầm
   nghĩa là người dùng nhận câu trả lời trống mà nhật ký báo mọi thứ bình
   thường, và lớp dự phòng không có cơ hội chạy.
2. Tắt suy luận mặc định: `reasoning: {"enabled": false}`. Đã đo ba cách —
   `effort: "minimal"` **không** có tác dụng (vẫn tiêu đủ 200 token nghĩ),
   `max_tokens: 0` bị provider từ chối, chỉ `enabled: false` là chạy
   (`finish_reason=stop`, 0 token nghĩ). Bật lại bằng `OPENROUTER_REASONING=on`.

Cả bốn chỗ gọi model ở đây đều là trích JSON hoặc trả lời ngắn dựa trên ngữ
liệu có sẵn — không việc nào cần suy luận nhiều bước.

## Lỗi chính xác đã sửa bằng prompt

Hỏi "san nao re nhat", agent trả lời **Mỹ Đình rẻ nhất, 110.000đ**. Con số
đúng, nhưng kết luận sai: Cầu Giấy **cũng** 110.000đ. Kiểm trong CSDL:

| sân | giá thấp nhất |
|---|---|
| Cầu Giấy | 110.000 |
| Mỹ Đình | 110.000 |
| Nguyễn An Ninh | 120.000 |

Đây không phải bịa — dữ liệu có thật trong ngữ liệu — mà là model đọc hồ sơ
đầu tiên rồi kết luận. Đã thêm vào prompt `ADVISORY` quy tắc: câu so sánh
phải đối chiếu **tất cả** hồ sơ, nhiều sân bằng nhau thì nói rõ là bằng nhau,
sân thiếu dữ liệu thì nói là thiếu chứ đừng loại âm thầm.

Sau khi sửa:

> "Cả Sân My Dinh và Sân Cau Giay đều có mức giá rẻ nhất là 110.000đ/giờ
> (khung 12:00-18:00)."

và "sân nào mở cửa sớm nhất" cũng nêu đúng cả hai sân cùng mở lúc 05:00.

## Kết quả chạy tay

`scripts/smoke_chat.py`: 11/11 câu vào đúng nhánh, 3-5 giây mỗi câu (lần gọi
đầu ~13s do nạp model nhúng). Câu ngoài phạm vi ("sân có bán bia không")
được trả lời là không có dữ liệu, không bịa.

**Chưa đo được bằng số:** chất lượng câu chữ và mức độ bám ngữ liệu của câu
trả lời cuối. `scripts/smoke_chat.py` chỉ in ra để người đọc, nó không chấm
điểm. Cần một bộ đo riêng cho khâu này.
