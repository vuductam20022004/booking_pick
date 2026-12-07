/* ============================================================================
   007 - Them cot toa do cho bang san
   ----------------------------------------------------------------------------
   Phuc vu tinh nang "san gan toi". Truoc day bang san chi co `diaChi` dang
   text tu do ("Cau Giay, Ha Noi"), khong tinh duoc khoang cach.

   DECIMAL(9,6): 6 chu so thap phan ~ 0.1 met, thua do chinh xac can thiet;
   pham vi +-999.999999 phu het lat (-90..90) va lng (-180..180).
   KHONG dung FLOAT de khong dinh sai so nhi phan khi so sanh / luu tru.

   Cot de NULL: san chua biet toa do van hop le. Tang tren phai xu ly
   truong hop nay chu khong duoc coi NULL la 0,0 (diem do nam giua Dai Tay
   Duong, se lam moi san chua co toa do thanh "gan" mot cach vo nghia).

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/007_add_toa_do_san.sql

   Script idempotent - kiem cot da ton tai chua.

   Muon lui lai:
     ALTER TABLE dbo.san DROP COLUMN latitude, longitude;
   ============================================================================ */

SET NOCOUNT ON;

IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('dbo.san') AND name = 'latitude')
BEGIN
    ALTER TABLE dbo.san ADD latitude DECIMAL(9,6) NULL;
    PRINT 'Da them cot san.latitude';
END
ELSE
    PRINT 'Cot san.latitude da co, bo qua';

IF NOT EXISTS (
        SELECT 1 FROM sys.columns
        WHERE object_id = OBJECT_ID('dbo.san') AND name = 'longitude')
BEGIN
    ALTER TABLE dbo.san ADD longitude DECIMAL(9,6) NULL;
    PRINT 'Da them cot san.longitude';
END
ELSE
    PRINT 'Cot san.longitude da co, bo qua';
