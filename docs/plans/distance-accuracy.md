# Kiểm thử khoảng cách từ khách đến sân

Khoảng cách hiển thị là độ dài đường chim bay giữa vị trí hiện tại mà thiết bị cung cấp và tọa độ đã xác minh của sân. Dùng mét với khoảng cách dưới 1 km và kilômét từ 1 km trở lên. Khoảng cách và thứ tự gần nhất dùng chung phép tính ở backend.

## Kế hoạch và tiêu chí nghiệm thu

| Bước | Việc cần làm | Bằng chứng nghiệm thu |
|---|---|---|
| 1. Kiểm hiện trạng | Chạy truy vấn từ `SanRepository` trên SQL Server với tọa độ kiểm thử. Tính lại bằng Haversine và đối chiếu tọa độ trong DB với migration 008. | Có kết quả cho điểm trùng, mốc dưới 10 m, mốc km, thứ tự gần nhất và biên bán kính. Có số lượng sân trùng dữ liệu mẫu và sân thiếu tọa độ. |
| 2. Xác minh tọa độ sân | Cho chủ sân hoặc quản trị viên xác nhận điểm ghim thực tế. Lưu trạng thái xác minh, thời gian và nguồn. Rà lại các sân có tọa độ từ migration 008. | Sân có điểm ghim đã xác minh mới được trả khoảng cách và đưa vào kết quả theo bán kính. Sân còn lại có thể tra cứu theo tên và địa chỉ. |
| 3. Tính và hiển thị | Java lọc bán kính và sắp xếp bằng giá trị chưa làm tròn. Đề xuất bổ sung `khoangCachMet` dạng số nguyên mét và giữ `khoangCachKm` cho app cũ. Chat và voice lấy giá trị từ Java. | Sai số làm tròn tối đa 1 m trên các điểm kiểm thử của công thức. Điểm 1.004 m nằm ngoài bán kính 1 km. Hai điểm lệch vài mét xếp đúng thứ tự. Thiếu tọa độ thì ẩn khoảng cách. Tọa độ ngoài miền, NaN, vô cực và bán kính không hợp lệ trả 400. |
| 4. Kiểm trên thiết bị thật | Nối vị trí mới từ hệ điều hành vào danh sách sân, chat và voice. Xử lý quyền, thời điểm lấy vị trí và độ chính xác thiết bị trả về. Hiển thị khoảng cách với cùng quy tắc đơn vị. | Đứng tại sân đã xác minh rồi di chuyển giữa hai mốc đã đo. Đối chiếu vị trí và khoảng cách từng lượt trong dung sai theo độ chính xác thiết bị. Thử từ chối quyền, tắt vị trí, vị trí cũ và đổi vị trí giữa các lượt. |

Nguồn tọa độ và độ chính xác được nghiệm thu riêng. Một số mét tính đúng với tọa độ trong DB vẫn có thể lệch nếu điểm ghim sân hoặc vị trí thiết bị lệch.

## Chạy kiểm thử SQL Server

Từ gốc repo, dùng Python của AI service có `pyodbc` và tài khoản Windows có quyền đọc bảng `dbo.san`. Mặc định kiểm DB dev `appDatSan` trên máy hiện tại. Các điểm kiểm thử nằm trong một CTE. Bài thử không ghi dữ liệu.

```powershell
.\ai-service\.venv\Scripts\python.exe -B -X utf8 .\evals\check_court_distances.py
```

Bài thử trả mã 1 khi có tiêu chí khoảng cách chưa đạt hoặc tìm thấy tọa độ trùng bộ mẫu. Bước nghiệm thu thiết bị cần source Flutter và thiết bị thật.

## Kết quả kiểm thử ngày 24/11/2026

Đã chạy truy vấn gốc trên SQL Server và gọi `GET /api/sans` trên Java vừa build từ working tree. Tọa độ phía khách trong hai bài thử là điểm kiểm thử. Dùng Haversine trên cùng mô hình Trái Đất bán kính 6.371 km để đối chiếu phép tính.

| Kiểm tra | Kết quả quan sát |
|---|---|
| Tọa độ sân trong DB dev | 24/24 sân có đủ tọa độ và cả 24 trùng với tâm quận/huyện trong migration 008. Chưa có bằng chứng xác minh vị trí thực những sân này. |
| Java tính và trả JSON | Điểm trùng trả `0 km`. 24 kết quả khớp Haversine trong độ làm tròn hiện tại, lệch tối đa 4,66 m. Request không gửi vị trí trả danh sách sân và không có trường `khoangCachKm`. |
| Độ chi tiết và thứ tự | 4,00 m trả 0 m. Hai điểm cách 42,03 m và 44,03 m đều trả 40 m. Điểm xa hơn đứng trước do sắp xếp theo ID khi giá trị đã làm tròn bằng nhau. |
| Biên bán kính | Điểm 1.003,98 m trả 1.000 m trong truy vấn SQL. API thật cũng trả sân cách 1.004 m khi yêu cầu bán kính 1 km. |
| Xác thực đầu vào | Thiếu kinh độ hoặc vĩ độ vượt miền trả HTTP 400. Vĩ độ `NaN` và bán kính `Infinity` trả HTTP 500. |
| AI và ứng dụng | Bộ offline qua 78 test Python và 4 ca hợp đồng chat. Bài thử tool xác nhận AI gửi tọa độ được cung cấp sang Java và dùng `khoangCachKm` từ Java. Chưa xác minh lấy GPS, màn hình và voice trên thiết bị thật. |

Bước 1 đã hoàn tất. Hệ thống đã có phép tính, còn tiêu chí sử dụng vị trí thật chưa đạt vì tọa độ sân ở DB dev đang trùng dữ liệu mẫu. Các mốc gần cũng chưa đạt tiêu chí độ chi tiết, sắp xếp và lọc bán kính. Kết quả của bài thử SQL là 3 kiểm tra đạt, 4 kiểm tra chưa đạt.
