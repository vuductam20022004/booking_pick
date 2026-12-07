/* ============================================================================
   015 - Import 35 san/CLB Pickleball thuc te tai Ha Noi (crawl 06/12/2026)
   ----------------------------------------------------------------------------
   Chen du 3 tang du lieu de app hien thi, loc theo khoang cach va dat san duoc:
     1) `san`      - thong tin san + toa do (latitude, longitude) + anh xoay vong
     2) `sanField` - san con A1..A4, V1..V4 theo quy mo tung cum san
     3) `timeSlot` - 3 khung gia 05:00-12:00, 12:00-18:00, 18:00-23:00

   Chay thu cong (bat buoc -f 65001 de giu tieng Viet UTF-8):
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C -f 65001 ^
            -i demo/src/main/resources/db/migration/015_seed_35_hanoi_pickleball_clubs.sql

   Script idempotent (khop theo nameSan) va chay trong transaction.
   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRANSACTION;

DECLARE @san TABLE (
    nameSan    NVARCHAR(100) PRIMARY KEY,
    diaChi     NVARCHAR(100),
    gioMoCua   NVARCHAR(50),
    chuThich   NVARCHAR(100),
    tienIch    NVARCHAR(100),
    rating     NVARCHAR(100),
    latitude   DECIMAL(9,6),
    longitude  DECIMAL(9,6),
    soSanA     INT,
    soSanV     INT,
    giaA_sang  INT, giaA_chieu INT, giaA_toi INT,
    giaV_sang  INT, giaV_chieu INT, giaV_toi INT
);

INSERT INTO @san
    (nameSan, diaChi, gioMoCua, chuThich, tienIch, rating, latitude, longitude,
     soSanA, soSanV, giaA_sang, giaA_chieu, giaA_toi, giaV_sang, giaV_chieu, giaV_toi)
VALUES
    -- Cau Giay
    (N'Cụm sân Pickleball TT VHTT Cầu Giấy',
     N'35 Trần Quý Kiên, Dịch Vọng, Cầu Giấy, Hà Nội',
     N'05:00 - 24:00',
     N'9 sân có mái che · SĐT: 0973 359 273',
     N'Mái che, Bãi đỗ xe, Đèn LED, WC',
     N'4.6', 21.036500, 105.792500,
     4, 4, 120000, 100000, 200000, 140000, 120000, 220000),

    (N'Sân Pickleball Ba Dừa (Yên Hòa)',
     N'Ngõ 2 Dương Đình Nghệ, Yên Hòa, Cầu Giấy, Hà Nội',
     N'05:00 - 24:00',
     N'8 sân ngoài trời · SĐT: 0977 151 590',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.019000, 105.788500,
     4, 4, 110000, 100000, 180000, 130000, 120000, 200000),

    (N'Sân Pickleball Stamina Hoàng Quốc Việt',
     N'Ngõ 106 Hoàng Quốc Việt, Nghĩa Đô, Cầu Giấy, Hà Nội',
     N'06:00 - 23:00',
     N'Trong nhà / mái che · SĐT: 0944 886 660',
     N'Mái che, Điều hòa, Bãi đỗ xe, Phòng thay đồ',
     N'4.7', 21.046800, 105.792400,
     4, 4, 160000, 160000, 240000, 180000, 180000, 260000),

    (N'Sân Pickleball Thành Đạt (Trương Công Giai)',
     N'75 - 79 Trương Công Giai, Dịch Vọng, Cầu Giấy, Hà Nội',
     N'05:00 - 23:00',
     N'8 sân ngoài trời · SĐT: 0967 976 116',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.031500, 105.793200,
     4, 4, 110000, 100000, 180000, 130000, 120000, 200000),

    -- Tay Ho
    (N'US. Pickleball Club (An Dương)',
     N'70 Phố An Dương, Yên Phụ, Tây Hồ, Hà Nội',
     N'05:00 - 24:00',
     N'Tổ hợp chuẩn Mỹ, mái che · SĐT: 0917 595 239',
     N'Mái che, Cafe, Phòng thay đồ chuẩn spa, Bãi đỗ xe',
     N'4.9', 21.053900, 105.844200,
     4, 4, 250000, 250000, 350000, 270000, 270000, 370000),

    (N'Hippi Club (Pickleball Hippi)',
     N'Ngõ 464 Âu Cơ, Nhật Tân, Tây Hồ, Hà Nội',
     N'06:00 - 24:00',
     N'8 sân ngoài trời chuẩn thi đấu · SĐT: 0793 108 888',
     N'Bãi đỗ xe, Cây xanh, Đèn LED, Nước uống',
     N'4.7', 21.078800, 105.821300,
     4, 4, 120000, 100000, 260000, 150000, 130000, 300000),

    (N'Sân Pickleball Âu Lạc',
     N'Ngõ 464 Âu Cơ, Nhật Tân, Tây Hồ, Hà Nội',
     N'06:00 - 23:00',
     N'6 sân ngoài trời thoáng mát · SĐT: 0964 585 433',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.077900, 105.822100,
     4, 4, 110000, 100000, 180000, 130000, 120000, 200000),

    (N'Arena Tây Hồ Pickleball',
     N'691 Lạc Long Quân, Tây Hồ, Hà Nội',
     N'06:00 - 22:00',
     N'6 sân tiêu chuẩn · SĐT: 0907 912 323',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.6', 21.072500, 105.812400,
     4, 4, 120000, 110000, 200000, 140000, 130000, 220000),

    -- Ba Dinh
    (N'Sân Pickleball ChubbyBall',
     N'Ngách 50/12 Ngõ 12 Nghĩa Dũng, Phúc Xá, Ba Đình, Hà Nội',
     N'05:00 - 23:00',
     N'8 sân ngoài trời rộng rãi · SĐT: 0373 957 889',
     N'Bãi đỗ xe ô tô, Căng tin, Đèn LED, WC',
     N'4.6', 21.046200, 105.847500,
     4, 4, 130000, 120000, 200000, 150000, 140000, 220000),

    (N'Sân Pickleball Ohlala (Hoàng Hoa Thám)',
     N'465B Hoàng Hoa Thám, Vĩnh Phúc, Ba Đình, Hà Nội',
     N'05:00 - 23:00',
     N'3 sân tiêu chuẩn · SĐT: 0987 300 081',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.041900, 105.812900,
     4, 4, 110000, 130000, 230000, 130000, 150000, 250000),

    (N'Sân Pickleball SWIN (Thụy Khuê)',
     N'266 Thụy Khuê, Ba Đình, Hà Nội',
     N'06:00 - 22:00',
     N'2 sân ngoài trời có mái che, khu vực an ninh',
     N'Mái che, Bãi đỗ xe, WC sạch sẽ',
     N'4.5', 21.044500, 105.819400,
     4, 4, 130000, 120000, 200000, 150000, 140000, 220000),

    -- Dong Da
    (N'ACE Pickleball Club (Pullman Hanoi)',
     N'40 Cát Linh / 61 Giảng Võ, Đống Đa, Hà Nội',
     N'06:00 - 23:00',
     N'4 sân mái che di động · SĐT: 0889 799 700',
     N'Mái che di động, Đèn LED chống chói, Bãi đỗ xe',
     N'4.8', 21.028500, 105.826600,
     4, 4, 170000, 170000, 260000, 200000, 200000, 290000),

    (N'Sân Pickleball Railway (Khâm Thiên)',
     N'2D Phố Khâm Thiên, Đống Đa, Hà Nội',
     N'05:00 - 23:00',
     N'4 sân mái che di động cao · SĐT: 0832 229 762',
     N'Mái che di động, Bãi đỗ xe, Nước uống, WC',
     N'4.6', 21.020900, 105.839800,
     4, 4, 160000, 160000, 250000, 180000, 180000, 270000),

    (N'Sân Pickleball Pickle Pit (Tôn Đức Thắng)',
     N'160 Tôn Đức Thắng, Hàng Bột, Đống Đa, Hà Nội',
     N'06:00 - 23:00',
     N'4 - 6 sân hiện đại có mái che',
     N'Mái che, Đèn LED chống chói, Bãi đỗ xe',
     N'4.6', 21.022600, 105.832300,
     4, 4, 120000, 110000, 230000, 140000, 130000, 250000),

    (N'Sân Pickleball Cổng B Ga Hà Nội',
     N'1 Trần Quý Cáp, Văn Chương, Đống Đa, Hà Nội',
     N'05:00 - 23:00',
     N'3 sân Asphalt có mái che · SĐT: 0333 466 886',
     N'Mái che di động, Đèn LED, Bãi đỗ xe',
     N'4.5', 21.024700, 105.839200,
     4, 4, 110000, 100000, 190000, 130000, 120000, 210000),

    -- Hoan Kiem
    (N'Sân Pickleball SWIN (Phạm Ngũ Lão)',
     N'33 Phạm Ngũ Lão, Phan Chu Trinh, Hoàn Kiếm, Hà Nội',
     N'06:00 - 22:00',
     N'Khuôn viên Nhà khách BQP · SĐT: 024 3825 4312',
     N'Bãi đỗ xe, Đèn chiếu sáng, An ninh tốt',
     N'4.6', 21.021800, 105.859400,
     4, 4, 150000, 140000, 220000, 170000, 160000, 240000),

    -- Hai Ba Trung
    (N'Sân Pickleball Bách Khoa',
     N'NTĐ ĐH Bách Khoa, 42 Tạ Quang Bửu, Hai Bà Trưng, Hà Nội',
     N'07:00 - 22:00',
     N'Trong nhà & ngoài trời · SĐT: 0983 061 980',
     N'Thảm chuẩn, Bãi đỗ xe rộng, Đèn LED, WC',
     N'4.7', 21.002900, 105.847300,
     4, 4, 120000, 110000, 180000, 140000, 130000, 200000),

    (N'Sân Pickleball Volley Vibes',
     N'962 Bạch Đằng (Kho K4B Cảng HN), Hai Bà Trưng, Hà Nội',
     N'05:00 - 24:00',
     N'6 sân có mái che · SĐT: 0977 508 430',
     N'Mái che, Bãi đỗ xe, Đèn LED, Nước uống',
     N'4.7', 21.007600, 105.869800,
     4, 4, 160000, 160000, 220000, 180000, 180000, 230000),

    (N'Sân Pickleball Zone 9 (Trần Thánh Tông)',
     N'9 Trần Thánh Tông, Bạch Đằng, Hai Bà Trưng, Hà Nội',
     N'06:00 - 22:00',
     N'2 sân trung tâm · SĐT: 0987 300 063',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.016900, 105.858800,
     4, 4, 100000, 130000, 220000, 120000, 150000, 250000),

    (N'ACE Pickleball Club (Times City)',
     N'Tầng B1, Tòa T5 Times City, 458 Minh Khai, Hai Bà Trưng, Hà Nội',
     N'06:00 - 23:00',
     N'Trong nhà TTTM hiện đại · SĐT: 0965 180 168',
     N'Điều hòa, Thảm tiêu chuẩn, Bãi đỗ xe hầm, WC',
     N'4.8', 20.994900, 105.868600,
     4, 4, 190000, 190000, 280000, 220000, 220000, 300000),

    -- Hoang Mai
    (N'Sân Pickleball NET Sports (Tam Trinh)',
     N'18 Tam Trinh, Mai Động, Hoàng Mai, Hà Nội',
     N'05:00 - 24:00',
     N'Cụm sân có mái che · SĐT: 0365 421 118',
     N'Mái che, Bãi đỗ xe, Đèn LED, Nước uống',
     N'4.6', 20.992700, 105.862200,
     4, 4, 130000, 130000, 210000, 150000, 150000, 230000),

    (N'All Day Pickleball (6 Kim Đồng)',
     N'6 Đường Kim Đồng, Giáp Bát, Hoàng Mai, Hà Nội',
     N'05:00 - 23:00',
     N'Mái che kiên cố, sơn Nova 7 lớp · SĐT: 0919 269 663',
     N'Mái che kiên cố, Đèn LED chống chói, Bãi đỗ xe',
     N'4.7', 20.982200, 105.842700,
     4, 4, 120000, 100000, 180000, 140000, 120000, 200000),

    (N'CLB Pickleball CC5 Gamuda Trần Phú',
     N'Đường 2.2 Gamuda Gardens, Trần Phú, Hoàng Mai, Hà Nội',
     N'05:00 - 23:00',
     N'KĐT Gamuda thoáng mát · SĐT: 0934 511 968',
     N'Bãi đỗ xe rộng, Đèn LED, Nước uống, WC',
     N'4.6', 20.971800, 105.873200,
     4, 4, 80000, 60000, 160000, 100000, 80000, 180000),

    -- Thanh Xuan
    (N'Sân Pickleball G.S77 (Khuất Duy Tiến)',
     N'Ngõ 12 Khuất Duy Tiến, Thanh Xuân Trung, Thanh Xuân, Hà Nội',
     N'05:00 - 24:00',
     N'8 - 11 sân mái che di động · SĐT: 0848 859 999',
     N'Mái che di động, Bãi đỗ xe rộng, Căng tin, WC',
     N'4.7', 20.996400, 105.799800,
     4, 4, 120000, 100000, 210000, 140000, 120000, 230000),

    (N'Sân Pickleball X20 (Phan Đình Giót)',
     N'35 Phan Đình Giót, Phương Liệt, Thanh Xuân, Hà Nội',
     N'05:00 - 23:00',
     N'3 sân ngoài trời khang trang · SĐT: 0987 300 041',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 20.991200, 105.835900,
     4, 4, 100000, 110000, 220000, 120000, 130000, 250000),

    (N'Sân Pickleball Pickfit (Ngụy Như Kon Tum)',
     N'107 Ngụy Như Kon Tum, Nhân Chính, Thanh Xuân, Hà Nội',
     N'05:00 - 24:00',
     N'5 sân trong nhà / có mái che cao cấp',
     N'Mái che, Điều hòa, Bãi đỗ xe, Phòng thay đồ',
     N'4.7', 21.000800, 105.802400,
     4, 4, 150000, 130000, 280000, 180000, 160000, 350000),

    -- Long Bien
    (N'Sân Pickleball Đảo Sen',
     N'125D Nguyễn Sơn, Gia Thụy, Long Biên, Hà Nội',
     N'05:00 - 23:00',
     N'Khu thể thao Đảo Sen · SĐT: 0825 815 815',
     N'Bãi đỗ xe rộng, Cafe, Đèn LED, WC',
     N'4.6', 21.048500, 105.881900,
     4, 4, 110000, 100000, 160000, 130000, 120000, 180000),

    (N'Sân Pickleball Lý Sơn (Lyson Pickleball)',
     N'Ngã ba Lý Sơn - Khai Sơn City, Thượng Thanh, Long Biên, Hà Nội',
     N'05:00 - 24:00',
     N'Cụm sân lớn chuẩn thi đấu · SĐT: 0916 637 979',
     N'Bãi đỗ xe ô tô, Đèn LED chuẩn thi đấu, Căng tin',
     N'4.8', 21.059200, 105.888400,
     4, 4, 150000, 150000, 230000, 170000, 170000, 250000),

    -- Nam Tu Liem
    (N'Sân Pickleball My Dink 5 (SVĐ Mỹ Đình)',
     N'Tầng 5 Khán đài B, SVĐ Mỹ Đình, 1 Lê Đức Thọ, Nam Từ Liêm, Hà Nội',
     N'05:00 - 24:00',
     N'Trong nhà / mái che · SĐT: 0928 018 086',
     N'Mái che, Bãi đỗ xe SVĐ, Đèn LED, Nước uống',
     N'4.7', 21.020500, 105.763800,
     4, 4, 150000, 150000, 210000, 170000, 170000, 230000),

    (N'Joyful Pickleball Club (Tố Hữu)',
     N'29 Tố Hữu, Trung Văn, Nam Từ Liêm, Hà Nội',
     N'05:00 - 23:00',
     N'6 sân ngoài trời rộng thoáng · SĐT: 0877 992 255',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.6', 20.994100, 105.788900,
     4, 4, 120000, 100000, 220000, 140000, 120000, 250000),

    -- Bac Tu Liem
    (N'Sân Pickleball 789 Club (Xuân Đỉnh)',
     N'151 Đường Xuân Đỉnh, Bắc Từ Liêm, Hà Nội',
     N'05:00 - 24:00',
     N'Trong nhà có mái che · SĐT: 0978 493 898',
     N'Mái che, Thảm chuẩn, Đèn LED, Bãi đỗ xe',
     N'4.6', 21.069500, 105.792800,
     4, 4, 130000, 130000, 190000, 150000, 150000, 210000),

    (N'Sân Pickleball PSC (Đông Ngạc)',
     N'20 Đông Thắng, Đông Ngạc, Bắc Từ Liêm, Hà Nội',
     N'05:00 - 23:00',
     N'3 sân trong nhà có mái che · SĐT: 0976 665 258',
     N'Mái che, Bãi đỗ xe, Nước uống, WC',
     N'4.5', 21.084600, 105.783200,
     4, 4, 110000, 100000, 190000, 130000, 120000, 210000),

    -- Ha Dong
    (N'Sân Pickleball LK-Pro (Văn Phú)',
     N'20/TT27 KĐT Văn Phú, Hà Đông, Hà Nội',
     N'05:00 - 22:00',
     N'4 sân mái che di động · SĐT: 0989 592 468',
     N'Mái che di động, Bãi đỗ xe, Đèn LED, WC',
     N'4.6', 20.962800, 105.764600,
     4, 4, 100000, 100000, 180000, 120000, 120000, 200000),

    -- Gia Lam
    (N'Sân Pickleball Daily Ocean Park',
     N'Tầng 3 Vincom Mega Mall, Vinhomes Ocean Park, Gia Lâm, Hà Nội',
     N'06:00 - 23:00',
     N'Trong nhà TTTM · SĐT: 0569 208 888',
     N'Điều hòa, Bãi đỗ xe TTTM, Phòng thay đồ, WC',
     N'4.8', 20.995000, 105.944500,
     4, 4, 120000, 100000, 200000, 140000, 120000, 220000),

    (N'Sân Pickleball Lotus Gia Lâm',
     N'Ngõ 234 Ngô Xuân Quảng, Trâu Quỳ, Gia Lâm, Hà Nội',
     N'05:00 - 24:00',
     N'Sân thoáng mát · SĐT: 0899 108 866',
     N'Bãi đỗ xe, Đèn LED, Nước uống, WC',
     N'4.5', 21.015600, 105.936800,
     4, 4, 100000, 100000, 150000, 120000, 120000, 170000);

/* Xoay vong anh tu cac san da co trong DB de tranh link anh 404. */
DECLARE @img TABLE (rn INT IDENTITY(0,1), url VARCHAR(1000));
INSERT INTO @img (url)
SELECT DISTINCT images
FROM dbo.san
WHERE nameSan IS NOT NULL AND images IS NOT NULL AND LTRIM(RTRIM(images)) <> '';

DECLARE @soAnh INT = (SELECT COUNT(*) FROM @img);

/* ---------------------------------------------------------------------------
   1. Bang san
   --------------------------------------------------------------------------- */
;WITH danhSach AS (
    SELECT s.*, (ROW_NUMBER() OVER (ORDER BY s.nameSan) - 1) AS thuTu
    FROM @san s
    WHERE NOT EXISTS (SELECT 1 FROM dbo.san x WHERE x.nameSan = s.nameSan)
)
INSERT INTO dbo.san
    (nameSan, diaChi, gioMoCua, chuThich, tienIch, rating, images, chu_san_id, status, latitude, longitude)
SELECT d.nameSan, d.diaChi, d.gioMoCua, d.chuThich, d.tienIch, d.rating,
       i.url, 1, 1, d.latitude, d.longitude
FROM danhSach d
LEFT JOIN @img i ON i.rn = CASE WHEN @soAnh > 0 THEN d.thuTu % @soAnh ELSE -1 END;

DECLARE @soSan INT;
SELECT @soSan = COUNT(*) FROM dbo.san s JOIN @san x ON x.nameSan = s.nameSan;
PRINT N'san            : ' + CAST(@soSan AS NVARCHAR(10)) + N' / 35 dong';

/* ---------------------------------------------------------------------------
   2. San con (sanField) - A1..A{soSanA} va V1..V{soSanV}
   --------------------------------------------------------------------------- */
INSERT INTO dbo.sanField (sanId, fieldId)
SELECT ns.id, f.fieldId
FROM dbo.san ns
JOIN @san s ON s.nameSan = ns.nameSan
JOIN dbo.field f
       ON (f.FieldName LIKE 'A[0-9]' AND CAST(SUBSTRING(f.FieldName, 2, 9) AS INT) <= s.soSanA)
       OR (f.FieldName LIKE 'V[0-9]' AND CAST(SUBSTRING(f.FieldName, 2, 9) AS INT) <= s.soSanV)
WHERE NOT EXISTS (
        SELECT 1 FROM dbo.sanField sf WHERE sf.sanId = ns.id AND sf.fieldId = f.fieldId
      );

DECLARE @soSanCon INT;
SELECT @soSanCon = COUNT(*)
FROM dbo.sanField sf
JOIN dbo.san ns ON ns.id = sf.sanId
JOIN @san x ON x.nameSan = ns.nameSan;
PRINT N'sanField       : ' + CAST(@soSanCon AS NVARCHAR(10)) + N' dong';

/* ---------------------------------------------------------------------------
   3. Bang gia (timeSlot) - 3 khung gio cho moi san con
   --------------------------------------------------------------------------- */
INSERT INTO dbo.timeSlot (sanFieldId, timeRange, price)
SELECT sf.sanFieldId, b.timeRange,
       CASE WHEN f.FieldName LIKE 'A%' THEN b.giaA ELSE b.giaV END
FROM dbo.sanField sf
JOIN dbo.san ns  ON ns.id = sf.sanId
JOIN @san s      ON s.nameSan = ns.nameSan
JOIN dbo.field f ON f.fieldId = sf.fieldId
CROSS APPLY (VALUES
        ('05:00-12:00', s.giaA_sang,  s.giaV_sang),
        ('12:00-18:00', s.giaA_chieu, s.giaV_chieu),
        ('18:00-23:00', s.giaA_toi,   s.giaV_toi)
    ) AS b(timeRange, giaA, giaV)
WHERE NOT EXISTS (
        SELECT 1 FROM dbo.timeSlot ts
        WHERE ts.sanFieldId = sf.sanFieldId AND ts.timeRange = b.timeRange
      );

DECLARE @soGia INT;
SELECT @soGia = COUNT(*)
FROM dbo.timeSlot ts
JOIN dbo.sanField sf ON sf.sanFieldId = ts.sanFieldId
JOIN dbo.san ns ON ns.id = sf.sanId
JOIN @san x ON x.nameSan = ns.nameSan;
PRINT N'timeSlot       : ' + CAST(@soGia AS NVARCHAR(10)) + N' dong';

COMMIT TRANSACTION;
