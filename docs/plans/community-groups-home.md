# Kế hoạch nhóm cộng đồng và Trang chủ Đặt sân

## Hiện trạng lúc lập kế hoạch và mục tiêu

Tab Cộng đồng hiện hiển thị các kèo từ đơn đặt sân. Nhắn tin riêng nằm ở màn Bạn bè và tin nhắn. Trang chủ lấy danh sách sân, có ô tìm kiếm chưa nối dữ liệu và ba lối tắt đang thiếu màn đích. Biểu tượng chat ở Trang chủ mở danh sách người dùng mẫu. [Cộng đồng hiện tại](../../app_dat_san_master/lib/features/community/presentation/community_screen.dart) · [Trang chủ hiện tại](../../app_dat_san_master/lib/features/home/presentation/screens/home_screen.dart)

Mục tiêu là cho người chơi tìm nhóm, tham gia và trao đổi trong phòng chat. Trang chủ giúp khách tìm sân, quay lại lịch đã đặt và tìm người chơi cùng bằng dữ liệu hiện có.

## Nhóm cộng đồng

Trong tab **Cộng đồng**, dùng hai mục **Nhóm** và **Xé vé**. Mục Nhóm có **Nhóm của tôi**, **Khám phá**, **Lời mời** và nút **Tạo nhóm**. Biểu tượng **Bạn bè và tin nhắn** mở luồng chat 1–1.

| Loại nhóm | Ai thấy thẻ nhóm | Cách tham gia | Quyền đọc và gửi tin |
|---|---|---|---|
| Công khai | Người dùng đã đăng nhập có thể tìm theo tên hoặc khu vực và xem mô tả, số thành viên | Bấm **Tham gia** để vào nhóm ngay | Thành viên đang hoạt động |
| Riêng tư | Thành viên tìm thấy trong **Nhóm của tôi**, người được mời thấy ở **Lời mời** | Chủ nhóm mời một tài khoản từ danh sách bạn bè. Người nhận chọn **Chấp nhận** hoặc **Từ chối** | Thành viên đang hoạt động sau khi nhận lời |

Người dùng đã đăng nhập tạo nhóm bằng tên, mô tả, khu vực tùy chọn và loại nhóm. Chủ nhóm quản lý lời mời, thu hồi quyền thành viên và ẩn tin vi phạm. Thành viên có thể rời nhóm. Người rời nhóm riêng tư hoặc bị thu hồi quyền chỉ quay lại khi chủ nhóm gửi lời mời mới. Thành viên mới có thể xem lịch sử chat của nhóm sau khi vào. Chủ nhóm cần chuyển quyền trước khi rời.

```mermaid
flowchart LR
    TAB["Cộng đồng"] --> GROUPS["Nhóm"]
    TAB --> GAMES["Xé vé"]
    GROUPS --> PUBLIC["Khám phá nhóm công khai"]
    GROUPS --> INVITE["Lời mời vào nhóm riêng tư"]
    PUBLIC -->|"Bấm Tham gia"| CHAT["Phòng chat của thành viên"]
    INVITE -->|"Chấp nhận lời mời"| CHAT
```

### Hợp đồng triển khai

- Java thêm API nhóm trong `/api/community/groups` cho tạo nhóm, khám phá, nhóm của tôi, lời mời, quản lý thành viên và tải/gửi tin. Mọi quyền lấy danh tính từ JWT. Kiểm quyền nhóm khi đọc danh sách thành viên hoặc lịch sử và khi gửi, kể cả truy cập trực tiếp bằng ID.
- SQL Server thêm `community_group`, `community_group_member` và `community_group_message`. Mỗi người có một trạng thái thành viên trong mỗi nhóm. Tạo nhóm và chuyển chủ dùng transaction để mỗi nhóm luôn có một chủ. Lời mời gắn với người nhận và chủ nhóm có thể thu hồi.
- Phòng chat v1 hỗ trợ chữ và emoji, hiển thị tên người gửi và thời điểm gửi. `before` phân trang lịch sử theo ID tin nhắn. `after` lấy thay đổi theo phiên bản của nhóm, gồm tin mới và tin vừa ẩn. Mỗi lượt gửi có UUID phía app để retry cùng một tin. Lấy thay đổi mỗi 4 giây khi phòng đang mở và app ở foreground.
- Flutter dùng lại `ApiClient`, `TokenStorage`, trạng thái lỗi và các thành phần hiển thị phù hợp từ chat 1–1. Khi quyền đã bị thu hồi, đóng phòng và bỏ nội dung nhóm khỏi state. Tránh ghi nội dung chat nhóm vào log.

## Trang chủ

Bố cục ưu tiên đặt sân và tìm kèo ngay phần đầu, theo sau là nội dung có ích với từng tài khoản.

```text
[Logo]                                      [Tin nhắn]
[Tìm sân theo tên hoặc địa chỉ]

[Đặt sân]          [Tìm kèo]          [Nhóm cộng đồng]

Lịch sắp tới                                 [Xem đơn]
  Sân · ngày · khung giờ

Khám phá sân                             [Xem tất cả]
  Ảnh sân · tên · địa chỉ · đánh giá

Kèo còn chỗ                              [Xem tất cả]
  Sân · ngày giờ · số chỗ còn lại

Nhóm của bạn / Khám phá nhóm                 [Xem nhóm]
  Tên nhóm · khu vực · số thành viên
```

| Phần | Dữ liệu và hành vi |
|---|---|
| Tìm kiếm và lối tắt | Nối ô tìm sân vào danh sách sân có từ khóa ban đầu. **Đặt sân** mở luồng hiện có, **Tìm kèo** mở mục Xé vé, **Nhóm cộng đồng** mở danh sách nhóm. Biểu tượng tin nhắn mở màn Bạn bè và tin nhắn thật. |
| Lịch sắp tới | Chọn khung giờ tương lai gần nhất từ lịch của chính khách đã đăng nhập, loại khung giờ đã bị từ chối. Dùng ngày giờ Việt Nam. Thẻ mở chi tiết đơn. Khi danh sách rỗng, các mục khám phá đứng ngay dưới lối tắt. |
| Khám phá sân | Dùng ảnh của sân, địa chỉ và điểm đánh giá động. Khoảng cách chỉ hiện khi có vị trí thiết bị và tọa độ sân đã xác minh. Kiểm thử trước ghi nhận DB dev dùng tọa độ mẫu theo tâm quận/huyện. [Kiểm thử khoảng cách](distance-accuracy.md) |
| Kèo còn chỗ | Lấy kèo đang nhận khách, còn chỗ và chưa đến giờ. Lấy số chỗ từ Java. Khi người dùng mở kèo đã thay đổi, hiển thị tình trạng hiện tại trước khi tham gia. |
| Nhóm | Ưu tiên nhóm tài khoản đã tham gia. Với tài khoản mới, đề xuất vài nhóm công khai đã đăng. Các lời mời riêng tư hiển thị trong đúng tài khoản người nhận. |

Dùng tông teal hiện có, ảnh sân thật và một kiểu thẻ thống nhất. Mỗi mục có trạng thái tải, rỗng và thử lại riêng. Nút **Đặt sân** nổi bật, ba lối tắt và các hàng thẻ vẫn dễ dùng trên màn hình nhỏ. Playtomic cũng mở luồng tìm kèo từ màn Home. Có thể áp dụng ý tưởng lối tắt này trực tiếp với dữ liệu Xé vé hiện có. [Cách Playtomic mở Find a match từ Home](https://playerhelp.playtomic.com/hc/en-gb/articles/19832151055121-How-to-sign-up-for-an-Open-Match-Padel-Tennis)

## Thứ tự triển khai và tiêu chí nghiệm thu

| Chặng | Việc thực hiện | Kết quả kiểm được |
|---|---|---|
| 1. Nền nhóm | Migration và API tạo, khám phá, tham gia, mời, rời và quản lý quyền thành viên. | Hai lần bấm tham gia tạo một thành viên. Người chỉ biết ID nhóm riêng tư vẫn bị từ chối đọc. Chỉ người được mời chấp nhận được. Chuyển chủ giữ đúng một chủ nhóm. |
| 2. Màn Nhóm | Gắn mục Nhóm và Xé vé vào tab Cộng đồng. Làm màn tạo nhóm, danh sách, lời mời và quản lý thành viên. | Cùng một APK hiển thị mỗi tài khoản đúng nhóm và lời mời của họ. Xé vé và Bạn bè mở đúng màn. |
| 3. Chat nhóm | Nối gửi, tải cũ, lấy tin mới, retry và làm mới quyền. | Hai tài khoản nhận tin tiếng Việt hai chiều. Gửi lại cùng UUID chỉ tạo một tin. Phân trang giữ đúng thứ tự khi gửi đồng thời. Người rời hoặc bị thu hồi quyền nhận kết quả từ chối ở lần tải/gửi tiếp theo. |
| 4. Trang chủ | Nối tìm sân, lối tắt, lịch gần nhất, kèo còn chỗ và nhóm. | Tìm theo tên và địa chỉ. Thành phần lịch, kèo và nhóm hiện đúng theo tài khoản, kể cả tài khoản mới, dữ liệu rỗng và lỗi mạng từng mục. |
| 5. Tích hợp | Chạy migration trên DB kiểm thử, dùng ba tài khoản kiểm công khai, riêng tư và người ngoài. Sau khi đạt, chạy thử trên emulator với dữ liệu demo. | Mở nhóm công khai từ Khám phá, nhận lời mời riêng tư từ tài khoản khác, chat giữa hai phiên và mở được lịch/kèo từ Trang chủ. Kiểm hồi quy đặt sân, Xé vé và chat 1–1. |

Chạy `.\evals\run.cmd --scope java` ở gốc repo. Chạy `flutter analyze --no-pub` và `flutter test --no-pub` trong `app_dat_san_master/`. Kiểm quyền và ghi đồng thời bằng Spring Boot với SQL Server kiểm thử. Kiểm điều hướng và bố cục trên emulator. Ghi kết quả vào checkpoint sau mỗi chặng triển khai.

## Bản dev

Migration `013_community_groups.sql` thêm ba bảng nhóm. Dữ liệu demo gồm **Pickleball cuối tuần (Demo)** công khai và **Nhóm luyện tập D1 (Demo)** riêng tư. Minh Anh đã vào nhóm công khai và nhận lời mời nhóm riêng tư từ Quốc Huy. [Checkpoint](../context/checkpoint.md)
