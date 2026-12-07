# Chạy vòng feedback với Codex

Chạy từ gốc repo trong PowerShell hoặc Command Prompt. Hai lệnh dùng Python trong `ai-service/.venv` nếu có, hoặc Python trên PATH.

```powershell
.\evals\run.cmd --scope all
.\harness\run.cmd --dry-run
.\harness\run.cmd --task .\.harness\task.md --scope all --max-rounds 3
```

Điền yêu cầu thật vào `.harness/task.md` theo [mẫu nhiệm vụ](templates/task.md). Thư mục `.harness/` lưu đầu vào và báo cáo cục bộ. Lệnh có `--task` cần Codex CLI đã đăng nhập, Maven với cache dependency sẵn và môi trường Python dự án. `--dry-run` kiểm tra baseline và kết thúc trước bước gọi model.

Trên môi trường khác, chạy `python3 -B harness/verify.py --scope all` hoặc `python3 -B harness/loop.py --task .harness/task.md` với Python và dependency tương ứng.

## Thành phần

| Đường dẫn | Vai trò |
|---|---|
| `AGENTS.md` | Điểm vào ngữ cảnh và hướng dẫn cho phiên Codex |
| `harness/codex/skills/` và `.agents/skills/` | Nguồn skill workflow và bản được Codex discover |
| `harness/codex/hooks.json` và `.codex/hooks.json` | Nguồn cấu hình và hook `Stop` của repo |
| `.codex/config.toml` | Chế độ approval và sandbox riêng của dự án |
| `harness/loop.py` | Điều phối một nhiệm vụ, kiểm exit code, gửi phản hồi vòng trước và dừng đúng điều kiện |
| `harness/worktree.py` | Chụp mốc file đã track và chưa track, sau đó tạo diff riêng của nhiệm vụ |
| `harness/verify.py` và `evals/` | Kiểm tra Python và Java cùng các ca hợp đồng `/chat` |
| `.harness/runs/<run>/` | `plan.json`, `task.diff`, `verify.json`, `review.json`, log và `result.json` |
| `.harness/latest.json` | Đường dẫn đến báo cáo của task CLI đã kết thúc gần nhất |
| `docs/context/checkpoint.md` | Bàn giao ngữ cảnh xuyên phiên |

## Một nhiệm vụ tự động

Runner kiểm tra baseline rồi giao nhiệm vụ cho Codex lập kế hoạch trong sandbox chỉ đọc. Một phiên có quyền ghi workspace thực hiện kế hoạch. Runner tự chạy kiểm tra và tạo diff theo mốc trước khi sửa. Khi kiểm tra pass, một phiên chỉ đọc review diff và tiêu chí nghiệm thu. Lỗi kiểm tra hoặc finding từ review trở thành đầu vào của lượt sửa kế tiếp. Mặc định tối đa ba lượt implement và 900 giây cho từng lệnh Codex.

Exit code `0` là pass, `1` là lỗi kiểm tra hoặc đã dùng hết số lượt sửa, `2` là bị chặn, `130` là bị ngắt. Mở `result.json` và log của lượt cuối để xem nguyên nhân. Runner giữ workspace ở trạng thái đã chạy để người dùng xem diff hoặc tiếp tục sửa. Mỗi workspace chỉ chạy một loop tại một thời điểm. Nếu phiên bị kill và để lại `.harness/loop.lock`, kiểm tra process đã dừng trước khi xóa thư mục khóa trống.

Plan/review dùng `read-only`, implement dùng `workspace-write` và các phiên CLI dùng `approval_policy=never`. Runner kiểm thay đổi Git index, HEAD và các file cấu hình/credential đã biết sau bước sửa. Diff bỏ nội dung file nhạy cảm đã nhận diện. Hãy dùng task và repo do bạn kiểm soát. Lệnh kiểm chạy code trong repo trên máy local, còn khả năng giới hạn tool của Codex phụ thuộc sandbox đang dùng. Nếu công việc cần sửa harness, eval hoặc cấu hình được bảo vệ, thực hiện nó trong một nhiệm vụ bảo trì trực tiếp.

## Kiểm tra chạy gì

- Scope `ai` chạy pytest có sẵn và bộ eval `/chat` qua FastAPI, LangGraph và Java HTTP client với fixture. Các ca kiểm tra FAQ có nguồn, đề xuất dùng giá quote, thiếu token và hỏi lại theo history. Verifier tắt nạp `.env` và tracing ở hai tiến trình kiểm thử.
- Scope `java` chạy `mvn -o test` với lựa chọn loại `DemoApplicationTests`, vì test đó khởi động Spring context cần SQL Server và Firebase. Có thể đặt `DATSAN_MAVEN_REPO` trỏ vào cache Maven. Báo cáo ghi số test thực chạy.
- Scope `all` chạy cả hai. Kiểm khoảng trắng mới áp dụng theo diff trong vòng tự động. Repo hiện chưa cấu hình linter riêng.
- Retrieval thật dùng `ai-service/eval/run_eval.py --show-misses` từ thư mục `ai-service` khi Qdrant và collection sẵn sàng. Xem [báo cáo và giới hạn](../ai-service/eval/REPORT.md). Chạy offline mặc định ghi rõ các kiểm tra live chưa chạy.

## Skill và hook trong phiên Codex

Phiên mới trong dự án được tin cậy nạp `.codex/config.toml` với `approval_policy = "never"` và `sandbox_mode = "workspace-write"`. Lệnh được phép trong sandbox chạy tự động. Thao tác cần quyền vượt sandbox bị chặn theo chế độ này. Cấu hình dự án ưu tiên hơn cấu hình người dùng khi mở phiên từ repo. [Thứ tự nạp cấu hình Codex](https://learn.chatgpt.com/docs/config-file/config-basic).

Nếu worktree mới chưa có config discovery, chạy `.\ai-service\.venv\Scripts\python.exe -B harness\install_codex.py` hoặc dùng `--dry-run` để xem đích. Script cần quyền ghi `.agents/` và `.codex/` của repo và kiểm trước khi ghi nếu file đích đã có. Có thể đọc bản nguồn trong `harness/codex/` ngay cả khi workspace hạn chế ghi hai thư mục discovery.

Trong phiên tương tác, gọi `$datsan-loop` với một yêu cầu. Có thể gọi riêng `$datsan-plan`, `$datsan-implement`, `$datsan-verify` hoặc `$datsan-review`. Các skill nghiệp vụ hiện có vẫn được định tuyến từ `AGENTS.md`. [Cách Codex nạp skill của repo](https://learn.chatgpt.com/docs/build-skills#where-codex-loads-local-skills).

Để bật kiểm tra cuối lượt tương tác, đặt `$env:DATSAN_VERIFY_ON_STOP = 'ai'` hoặc `'all'` trước khi mở Codex. Nếu CLI yêu cầu xác nhận hook của project, xem cấu hình trong `/hooks`. Hook có thể trả lỗi vào một lượt sửa bổ sung. Runner dùng verify riêng ở mỗi vòng. [Cơ chế trust và Stop hook của Codex](https://learn.chatgpt.com/docs/hooks).

Các phiên tự động dùng stdin và schema phản hồi của `codex exec`. [Tài liệu Codex non-interactive](https://learn.chatgpt.com/docs/non-interactive-mode).
