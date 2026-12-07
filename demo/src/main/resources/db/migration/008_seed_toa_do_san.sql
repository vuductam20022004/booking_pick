/* ============================================================================
   008 - Seed toa do cho 24 san dang co
   ----------------------------------------------------------------------------
   TOA DO LA GAN DUNG: lay theo trung tam quan/huyen ma san do thuoc ve, KHONG
   phai toa do do thuc dia. Sai so co the vai tram met den vai km trong cung
   mot quan. Du de sap xep "san nao gan hon", KHONG du de chi duong.

   Ly do khong geocode tu `diaChi`: nhieu dia chi qua mo ho ("Cau Giay, Ha
   Noi"), geocode ra cung mot diem giua quan - tuc khong tot hon cach nay, ma
   lai them phu thuoc API key va quota.

   Huong dung that: them man hinh cho chu san tu chon diem tren ban do roi ghi
   de 2 cot nay. Script nay chi de demo chay duoc ngay.

   Chay thu cong mot lan (sau khi da chay 007):
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/008_seed_toa_do_san.sql

   Script idempotent - chi ghi vao san CHUA co toa do, nen chay lai se khong
   de len toa do ma chu san da tu chinh.

   Muon lui lai:
     UPDATE dbo.san SET latitude = NULL, longitude = NULL;
   ============================================================================ */

SET NOCOUNT ON;

DECLARE @toaDo TABLE (
    nameSan   NVARCHAR(100) PRIMARY KEY,
    latitude  DECIMAL(9,6),
    longitude DECIMAL(9,6)
);

INSERT INTO @toaDo (nameSan, latitude, longitude)
VALUES
    (N'San Pickleball Cau Giay', 21.030800, 105.790600),
    (N'San Pickleball My Dinh', 21.019600, 105.764000),
    (N'San Pickleball Hoang Mai', 20.975700, 105.856000),
    (N'Pickall ball Nguyen An Ninh', 20.989000, 105.845000),
    (N'San Pickleball Ba Dinh', 21.035200, 105.814500),
    (N'San Pickleball Bac Tu Liem', 21.070000, 105.760000),
    (N'San Pickleball Chuong My', 20.920000, 105.700000),
    (N'San Pickleball Dan Phuong', 21.100000, 105.670000),
    (N'San Pickleball Dong Anh', 21.140000, 105.840000),
    (N'San Pickleball Dong Da', 21.012200, 105.826700),
    (N'San Pickleball Gia Lam', 21.030000, 105.940000),
    (N'San Pickleball Ha Dong', 20.971000, 105.775000),
    (N'San Pickleball Hai Ba Trung', 21.007000, 105.850000),
    (N'San Pickleball Hoai Duc', 21.030000, 105.700000),
    (N'San Pickleball Hoan Kiem', 21.028500, 105.854200),
    (N'San Pickleball Long Bien', 21.037600, 105.890000),
    (N'San Pickleball Me Linh', 21.180000, 105.710000),
    (N'San Pickleball Phu Xuyen', 20.740000, 105.900000),
    (N'San Pickleball Quoc Oai', 20.990000, 105.640000),
    (N'San Pickleball Son Tay', 21.140000, 105.500000),
    (N'San Pickleball Tay Ho', 21.071200, 105.822200),
    (N'San Pickleball Thach That', 21.030000, 105.560000),
    (N'San Pickleball Thanh Tri', 20.930000, 105.850000),
    (N'San Pickleball Thanh Xuan', 20.994700, 105.806500);

/* Chi dien vao cho con trong - khong ghi de du lieu da co. */
UPDATE s
SET s.latitude  = t.latitude,
    s.longitude = t.longitude
FROM dbo.san s
JOIN @toaDo t ON t.nameSan = s.nameSan
WHERE s.latitude IS NULL OR s.longitude IS NULL;

DECLARE @coToaDo INT, @tongSan INT, @thieu INT;
SELECT @coToaDo = COUNT(*) FROM dbo.san
WHERE nameSan IS NOT NULL AND latitude IS NOT NULL AND longitude IS NOT NULL;
SELECT @tongSan = COUNT(*) FROM dbo.san WHERE nameSan IS NOT NULL;
PRINT 'san co toa do : ' + CAST(@coToaDo AS VARCHAR(10))
      + ' / ' + CAST(@tongSan AS VARCHAR(10));

SELECT @thieu = COUNT(*) FROM @toaDo t
WHERE NOT EXISTS (SELECT 1 FROM dbo.san s WHERE s.nameSan = t.nameSan);
IF @thieu > 0
    PRINT 'CANH BAO: ' + CAST(@thieu AS VARCHAR(10))
          + ' ten san trong danh sach khong co trong bang san';

/* Chan du lieu vo ly lot vao sau nay. */
IF EXISTS (SELECT 1 FROM dbo.san
           WHERE latitude IS NOT NULL
             AND (latitude NOT BETWEEN -90 AND 90 OR longitude NOT BETWEEN -180 AND 180))
    PRINT 'CANH BAO: co san toa do nam ngoai pham vi hop le';
