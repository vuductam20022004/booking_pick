# Dịch vụ đi kèm khi đặt sân

Khách xem menu của từng sân, chọn số lượng khi đặt và thấy phần dịch vụ trong tổng tiền. Mỗi mục tính một lần theo số lượng khách chọn cho cả đơn.

| Nhóm | Ví dụ cấu hình theo sân |
|---|---|
| Đồ uống | Nước suối, nước điện giải, trà |
| Đồ ăn | Bánh mì, snack, trái cây |
| Dụng cụ | Thuê vợt, thuê bóng, bộ dụng cụ cho người mới |
| Tiện ích trả phí | Khăn lạnh, tủ đồ, thuê chỗ gửi xe |
| Combo | Nước và khăn lạnh, bộ vợt và bóng |

## Các bước

1. Thêm danh mục có giá nguyên đồng, đơn vị và trạng thái bán theo sân. Màn chi tiết công khai chỉ hiện mục đang bán. Nhân sự vận hành cấu hình menu theo từng cơ sở trong SQL Server. Dữ liệu mẫu dùng để thử riêng.
2. Cho Flutter chọn tối đa 20 mục, mỗi mục từ 1 đến 20 đơn vị. App gửi ID và số lượng. Java kiểm sân, trạng thái, trùng ID và tính cùng giá slot cho quote lẫn tạo đơn. Chốt giá khách đã xem bằng `expectedTotalPrice`. Giá đổi thì trả 409 để app báo giá lại.
3. Lưu tên, đơn vị, số lượng và đơn giá vào đơn trong cùng transaction. Retry cùng khóa trả đơn đã lưu. Flutter hiển thị tiền sân, tiền dịch vụ và tổng. MoMo tính theo tổng đã ghi; lịch sử đọc dịch vụ của đúng chủ đơn.
4. Kiểm đơn cũ, đơn không chọn dịch vụ, ID sai sân/hết bán, giá thay đổi, truy cập lịch sử sai chủ, gửi lặp và số tiền MoMo với fixture.

## Hợp đồng

- `GET /api/sans/{clubId}/services` trả `id`, `name`, `category`, `unit` và `unitPrice` của các mục đang bán.
- `POST /api/bookings/quote` và `POST /api/bookings` nhận thêm `services: [{"serviceId": 1, "quantity": 2}]` tùy chọn. Quote thêm `courtTotal`, `serviceTotal` và chi tiết `services`. `totalPrice` là tổng hai khoản.
- `POST /api/bookings` nhận `expectedTotalPrice` tùy chọn. Flutter gửi giá khách vừa xác nhận và khóa retry. Phản hồi tạo đơn giữ `id` và `totalPrice`.
- Lịch sử trả thêm `bookingId`. `GET /api/bookings/{bookingId}/services` trả snapshot cho chủ đơn có JWT.

Phạm vi này đặt dịch vụ cùng đơn sân. Các lựa chọn được cấu hình theo cơ sở và quản lý bằng danh mục đang bán. Khách nhận dịch vụ tại sân. Các client cũ có thể gửi đơn chỉ có khung giờ.

## Cấu hình menu

Chạy [migration 010](../../demo/src/main/resources/db/migration/010_court_services.sql) trên DB mục tiêu trước khi bật phiên bản app. Migration tạo hai bảng và có thể chạy lại.

Ví dụ dưới đây dùng để tạo menu cho **một sân thử**. Chọn ID sân và xác nhận tên, đơn vị, giá trước khi dùng ở sân đang hoạt động.

```sql
DECLARE @clubId BIGINT = NULL; -- Điền san.id của sân cần cấu hình.

IF NOT EXISTS (SELECT 1 FROM dbo.san WHERE id = @clubId)
BEGIN
    THROW 50001, 'Chon san.id hop le truoc khi tao menu.', 1;
END;

INSERT INTO dbo.court_addon (club_id, name, category, unit, unit_price)
SELECT @clubId, m.name, m.category, m.unit, m.unit_price
FROM (VALUES
    (N'Nước suối', 'DRINK', N'chai', 10000),
    (N'Nước điện giải', 'DRINK', N'chai', 20000),
    (N'Snack', 'FOOD', N'gói', 15000),
    (N'Thuê vợt', 'EQUIPMENT', N'buổi', 30000),
    (N'Tủ đồ', 'AMENITY', N'lượt', 15000),
    (N'Combo nước và khăn lạnh', 'COMBO', N'bộ', 25000)
) AS m(name, category, unit, unit_price)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.court_addon a WHERE a.club_id = @clubId AND a.name = m.name
);
```

Dùng `active = 0` khi tạm ngừng bán. Chỉnh giá trong menu có hiệu lực cho báo giá mới. Lịch sử tiếp tục hiển thị giá đã lưu tại thời điểm tạo đơn.

## Kết quả bàn giao ngày 24/11/2026

- Java qua 14 test, Python qua 78 test và chat eval qua 4 ca. Flutter qua 26 test. Analyzer không báo vấn đề.
- Kiểm API trên SQL Server cô lập đã qua danh mục công khai, lọc mục ngừng bán, đơn cũ, dịch vụ sai sân, số lượng sai, giá đổi và quyền xem chi tiết. Hai lượt gửi đồng thời cùng key trả cùng đơn và lưu một dòng dịch vụ.
- Cổng MoMo giả nhận 124.000 đ từ đơn có tiền sân 100.000 đ và dịch vụ 24.000 đ. Thử đổi giá trong danh mục sau khi đặt vẫn đọc được giá cũ ở lịch sử.
- Đã áp dụng migration 010 trên `appDatSan` nội bộ. Hai bảng đã sẵn sàng và menu đang trống để nhân sự vận hành nhập dữ liệu thật. Thanh toán MoMo trên thiết bị chưa chạy trong đợt này.
