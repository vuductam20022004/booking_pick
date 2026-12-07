/* ============================================================================
   005 - Them 20 san vao danh sach, kem san con va bang gia
   ----------------------------------------------------------------------------
   Khong chi INSERT vao bang `san`. Mot san chi co dong trong `san` thi app
   hien thi duoc nhung DAT LA 400 PRICE_NOT_CONFIGURED, vi tu khi
   BookingServiceImpl goi IPricingService thi gia phai doc tu `timeSlot`.
   Nen script lam ca 3 tang:
     1) `san`      - thong tin hien thi (ten, dia chi, gio, tien ich, rating)
     2) `sanField` - san con cua tung san, lay tu bang `field` co san (A1-A4, V1-V4)
     3) `timeSlot` - 3 khung gia moi san con: 05:00-12:00, 12:00-18:00, 18:00-23:00
                     Dung DUNG 3 khung nay vi PricingServiceImpl.parseBand doc
                     dinh dang HH:mm-HH:mm va findBand khop theo gio BAT DAU.

   Quy uoc du lieu da theo dung bang hien co:
     - chu_san_id = 1 (hien chi co mot chu san trong bang chuSan), status = 1
     - tieng Viet KHONG dau, giong 4 san dang co
     - `images` lay lai dung cac URL cua 4 san cu, xoay vong - de khong dinh
       anh 404 vi URL tu bia ra
     - san chi co san A thi cot gia V de 0 va KHONG sinh san con V nao

   Khong tac dong gi den 20 dong rac (nameSan IS NULL) dang co. Muon don:
     DELETE FROM san WHERE nameSan IS NULL AND diaChi IS NULL;

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/005_seed_20_san.sql

   Script idempotent - khop theo nameSan nen chay lai khong them trung.

   Muon lui lai (xoa dung 20 san nay va moi thu treo theo):
     DELETE ts FROM timeSlot ts JOIN sanField sf ON sf.sanFieldId = ts.sanFieldId
       JOIN san s ON s.id = sf.sanId WHERE s.nameSan IN (SELECT nameSan FROM ...);
   ============================================================================ */

SET NOCOUNT ON;

/* ---------------------------------------------------------------------------
   Du lieu nguon
   --------------------------------------------------------------------------- */
DECLARE @san TABLE (
    nameSan    NVARCHAR(100) PRIMARY KEY,
    diaChi     NVARCHAR(100),
    gioMoCua   NVARCHAR(50),
    chuThich   NVARCHAR(100),
    tienIch    NVARCHAR(100),
    rating     NVARCHAR(100),
    soSanA     INT,
    soSanV     INT,
    giaA_sang  INT, giaA_chieu INT, giaA_toi INT,
    giaV_sang  INT, giaV_chieu INT, giaV_toi INT
);

INSERT INTO @san
    (nameSan, diaChi, gioMoCua, chuThich, tienIch, rating,
     soSanA, soSanV, giaA_sang, giaA_chieu, giaA_toi, giaV_sang, giaV_chieu, giaV_toi)
VALUES
    (N'San Pickleball Thanh Xuan', N'So 12 Nguyen Trai, Thanh Xuan, Ha Noi', N'05:00 - 23:00', N'San trong nha, co dieu hoa', N'Bai do xe, Nuoc uong, WC', N'4.6', 4, 2, 120000, 110000, 150000, 140000, 130000, 170000),
    (N'San Pickleball Dong Da', N'So 45 Tay Son, Dong Da, Ha Noi', N'05:00 - 23:00', N'Gan truong hoc, dong khach gio toi', N'Bai do xe, Den chieu sang, WC', N'4.4', 3, 2, 110000, 100000, 140000, 130000, 120000, 160000),
    (N'San Pickleball Ba Dinh', N'So 8 Doi Can, Ba Dinh, Ha Noi', N'05:30 - 22:30', N'San tieu chuan thi dau', N'Bai do xe, Phong thay do, Nuoc uong', N'4.8', 4, 4, 140000, 130000, 180000, 160000, 150000, 200000),
    (N'San Pickleball Tay Ho', N'So 100 Lac Long Quan, Tay Ho, Ha Noi', N'06:00 - 23:00', N'View ho, thoang mat', N'Bai do xe, Cafe, WC', N'4.7', 3, 3, 130000, 120000, 170000, 150000, 140000, 190000),
    (N'San Pickleball Long Bien', N'So 25 Nguyen Van Cu, Long Bien, Ha Noi', N'05:00 - 22:00', N'San ngoai troi, mat san moi', N'Bai do xe, Nuoc uong', N'4.2', 4, 0, 100000, 95000, 130000, 0, 0, 0),
    (N'San Pickleball Ha Dong', N'So 70 Quang Trung, Ha Dong, Ha Noi', N'05:00 - 23:00', N'Gia hop ly cho nhom dong', N'Bai do xe, WC, Cho thue vot', N'4.3', 4, 2, 95000, 90000, 125000, 115000, 110000, 145000),
    (N'San Pickleball Hoan Kiem', N'So 5 Hang Bai, Hoan Kiem, Ha Noi', N'06:00 - 22:00', N'Trung tam, nen dat truoc', N'Nuoc uong, Phong thay do', N'4.9', 2, 2, 160000, 150000, 200000, 180000, 170000, 220000),
    (N'San Pickleball Bac Tu Liem', N'So 33 Pham Van Dong, Bac Tu Liem, Ha Noi', N'05:00 - 23:00', N'Bai do xe rong', N'Bai do xe, Den chieu sang, Nuoc uong', N'4.5', 4, 3, 115000, 105000, 145000, 135000, 125000, 165000),
    (N'San Pickleball Gia Lam', N'So 18 Ngo Xuan Quang, Gia Lam, Ha Noi', N'05:30 - 22:30', N'San moi khai truong', N'Bai do xe, WC', N'4.1', 3, 1, 100000, 95000, 130000, 120000, 115000, 150000),
    (N'San Pickleball Dong Anh', N'So 2 Cao Lo, Dong Anh, Ha Noi', N'05:00 - 22:00', N'Phu hop nguoi moi choi', N'Bai do xe, Cho thue vot', N'4.0', 3, 0, 90000, 85000, 120000, 0, 0, 0),
    (N'San Pickleball Hai Ba Trung', N'So 56 Bach Mai, Hai Ba Trung, Ha Noi', N'05:00 - 23:00', N'San trong nha, choi duoc khi mua', N'Bai do xe, Dieu hoa, Nuoc uong, WC', N'4.7', 4, 4, 135000, 125000, 175000, 155000, 145000, 195000),
    (N'San Pickleball Thanh Tri', N'So 9 Ngoc Hoi, Thanh Tri, Ha Noi', N'05:00 - 22:00', N'Yen tinh, it dong', N'Bai do xe, WC', N'4.2', 2, 2, 100000, 95000, 130000, 120000, 115000, 150000),
    (N'San Pickleball Me Linh', N'So 14 Quang Minh, Me Linh, Ha Noi', N'05:30 - 22:00', N'San ngoai troi 4 mat luoi', N'Bai do xe, Nuoc uong', N'3.9', 3, 0, 90000, 85000, 115000, 0, 0, 0),
    (N'San Pickleball Son Tay', N'So 21 Chua Thong, Son Tay, Ha Noi', N'05:00 - 22:00', N'Gan trung tam thi xa', N'Bai do xe, WC, Cafe', N'4.3', 2, 2, 105000, 100000, 135000, 125000, 120000, 155000),
    (N'San Pickleball Chuong My', N'So 7 Chuc Son, Chuong My, Ha Noi', N'05:30 - 21:30', N'San co mai che', N'Bai do xe, Nuoc uong', N'4.0', 2, 1, 95000, 90000, 120000, 115000, 110000, 140000),
    (N'San Pickleball Hoai Duc', N'So 40 Tram Troi, Hoai Duc, Ha Noi', N'05:00 - 22:30', N'Mat san cao su chong truot', N'Bai do xe, Phong thay do, WC', N'4.5', 3, 2, 110000, 105000, 140000, 130000, 125000, 160000),
    (N'San Pickleball Thach That', N'So 3 Lien Quan, Thach That, Ha Noi', N'05:30 - 21:30', N'San moi, gia uu dai', N'Bai do xe, Nuoc uong', N'4.1', 2, 1, 90000, 85000, 115000, 110000, 105000, 135000),
    (N'San Pickleball Dan Phuong', N'So 11 Tay Dang, Dan Phuong, Ha Noi', N'05:00 - 22:00', N'Co huan luyen vien theo gio', N'Bai do xe, Cho thue vot, WC', N'4.4', 3, 2, 105000, 100000, 135000, 125000, 120000, 155000),
    (N'San Pickleball Quoc Oai', N'So 6 Quoc Oai, Quoc Oai, Ha Noi', N'05:30 - 21:30', N'San ngoai troi, thoang', N'Bai do xe, Nuoc uong', N'3.8', 2, 0, 85000, 80000, 110000, 0, 0, 0),
    (N'San Pickleball Phu Xuyen', N'So 19 Phu Minh, Phu Xuyen, Ha Noi', N'05:00 - 21:30', N'Phuc vu ca nhom thieu nhi', N'Bai do xe, WC, Nuoc uong', N'4.0', 2, 1, 85000, 80000, 110000, 105000, 100000, 130000);

/* Anh: xoay vong theo cac URL cua san dang co. */
DECLARE @img TABLE (rn INT IDENTITY(0,1), url VARCHAR(1000));
INSERT INTO @img (url)
SELECT images FROM san
WHERE nameSan IS NOT NULL AND images IS NOT NULL
ORDER BY id;

DECLARE @soAnh INT = (SELECT COUNT(*) FROM @img);

/* ---------------------------------------------------------------------------
   1. Bang san
   --------------------------------------------------------------------------- */
;WITH danhSach AS (
    SELECT s.*, (ROW_NUMBER() OVER (ORDER BY s.nameSan) - 1) AS thuTu
    FROM @san s
    WHERE NOT EXISTS (SELECT 1 FROM san x WHERE x.nameSan = s.nameSan)
)
INSERT INTO san (nameSan, diaChi, gioMoCua, chuThich, tienIch, rating, images, chu_san_id, status)
SELECT d.nameSan, d.diaChi, d.gioMoCua, d.chuThich, d.tienIch, d.rating,
       i.url, 1, 1
FROM danhSach d
LEFT JOIN @img i ON i.rn = CASE WHEN @soAnh > 0 THEN d.thuTu % @soAnh ELSE -1 END;

DECLARE @soSan INT;
SELECT @soSan = COUNT(*) FROM san s JOIN @san x ON x.nameSan = s.nameSan;
PRINT 'san            : ' + CAST(@soSan AS VARCHAR(10)) + ' / 20 dong';

/* ---------------------------------------------------------------------------
   2. San con - A1..A{soSanA} va V1..V{soSanV}
   --------------------------------------------------------------------------- */
INSERT INTO sanField (sanId, fieldId)
SELECT ns.id, f.fieldId
FROM san ns
JOIN @san s ON s.nameSan = ns.nameSan
JOIN field f
       ON (f.FieldName LIKE 'A[0-9]' AND CAST(SUBSTRING(f.FieldName, 2, 9) AS INT) <= s.soSanA)
       OR (f.FieldName LIKE 'V[0-9]' AND CAST(SUBSTRING(f.FieldName, 2, 9) AS INT) <= s.soSanV)
WHERE NOT EXISTS (
        SELECT 1 FROM sanField sf WHERE sf.sanId = ns.id AND sf.fieldId = f.fieldId
      );

DECLARE @soSanCon INT;
SELECT @soSanCon = COUNT(*)
FROM sanField sf JOIN san ns ON ns.id = sf.sanId JOIN @san x ON x.nameSan = ns.nameSan;
PRINT 'sanField       : ' + CAST(@soSanCon AS VARCHAR(10)) + ' / 93 dong';

/* ---------------------------------------------------------------------------
   3. Bang gia - 3 khung cho moi san con
   --------------------------------------------------------------------------- */
INSERT INTO timeSlot (sanFieldId, timeRange, price)
SELECT sf.sanFieldId, b.timeRange,
       CASE WHEN f.FieldName LIKE 'A%' THEN b.giaA ELSE b.giaV END
FROM sanField sf
JOIN san ns  ON ns.id = sf.sanId
JOIN @san s  ON s.nameSan = ns.nameSan
JOIN field f ON f.fieldId = sf.fieldId
CROSS APPLY (VALUES
        ('05:00-12:00', s.giaA_sang,  s.giaV_sang),
        ('12:00-18:00', s.giaA_chieu, s.giaV_chieu),
        ('18:00-23:00', s.giaA_toi,   s.giaV_toi)
    ) AS b(timeRange, giaA, giaV)
WHERE NOT EXISTS (
        SELECT 1 FROM timeSlot ts
        WHERE ts.sanFieldId = sf.sanFieldId AND ts.timeRange = b.timeRange
      );

DECLARE @soGia INT;
SELECT @soGia = COUNT(*)
FROM timeSlot ts
JOIN sanField sf ON sf.sanFieldId = ts.sanFieldId
JOIN san ns ON ns.id = sf.sanId
JOIN @san x ON x.nameSan = ns.nameSan;
PRINT 'timeSlot       : ' + CAST(@soGia AS VARCHAR(10)) + ' / 279 dong';
