/* ============================================================================
   009 - Mot nguoi mot danh gia moi san: don trung + unique index
   ----------------------------------------------------------------------------
   Bang danhGia hien KHONG co rang buoc nao, nen mot nguoi dang duoc nhieu
   danh gia cho cung mot san. Du lieu dang co: user 1 co 3 danh gia cho san 1,
   user 2 co 2 danh gia cho san 1 - tat ca 5 sao, noi dung lap, giong du lieu
   seed hon la danh gia that.

   Viec nay phai lam TRUOC khi so sao tro thanh so thuc tinh tu bang nay: con
   trung thi mot nguoi tu keo diem trung binh len bao nhieu cung duoc.

   XOA DU LIEU: buoc 1 xoa cac ban trung, GIU ban MOI NHAT (id lon nhat) cua
   moi cap (san_id, user_id). Voi du lieu hien tai la xoa 3 dong, con lai 2.

   Unique index co dieu kien (filtered): bo qua dong thieu san_id/user_id. Neu
   dung unique index thuong, SQL Server coi cac NULL la bang nhau nen chi cho
   dung MOT dong thieu khoa - khong phai y muon o day.

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/009_danhgia_unique.sql

   Script idempotent - chay lai khong xoa them (het trung) va khong tao lai index.

   Muon lui lai (khong phuc hoi duoc cac dong da xoa):
     DROP INDEX UQ_danhGia_san_user ON dbo.danhGia;
   ============================================================================ */

SET NOCOUNT ON;

/* BAT BUOC cho buoc tao filtered index ben duoi: SQL Server tu choi
   CREATE INDEX co dieu kien WHERE khi QUOTED_IDENTIFIER dang OFF (loi Msg
   1934). sqlcmd mac dinh OFF neu khong truyen -I, nen dat ngay trong script
   de chay bang client nao cung duoc. */
SET QUOTED_IDENTIFIER ON;

/* ---------------------------------------------------------------------------
   1. Don cac danh gia trung cua cung mot nguoi cho cung mot san
   --------------------------------------------------------------------------- */
DECLARE @truocKhiDon INT, @daXoa INT;
SELECT @truocKhiDon = COUNT(*) FROM dbo.danhGia;

DELETE d
FROM dbo.danhGia AS d
WHERE d.san_id IS NOT NULL
  AND d.user_id IS NOT NULL
  AND d.id < (
        SELECT MAX(x.id) FROM dbo.danhGia AS x
        WHERE x.san_id = d.san_id AND x.user_id = d.user_id
      );

SET @daXoa = @@ROWCOUNT;
PRINT 'danhGia: co ' + CAST(@truocKhiDon AS VARCHAR(10))
      + ' dong, da xoa ' + CAST(@daXoa AS VARCHAR(10)) + ' dong trung';

/* ---------------------------------------------------------------------------
   2. Rang buoc mot nguoi mot danh gia moi san
   --------------------------------------------------------------------------- */
IF NOT EXISTS (
        SELECT 1 FROM sys.indexes
        WHERE name = 'UQ_danhGia_san_user' AND object_id = OBJECT_ID('dbo.danhGia'))
BEGIN
    CREATE UNIQUE INDEX UQ_danhGia_san_user
        ON dbo.danhGia (san_id, user_id)
        WHERE san_id IS NOT NULL AND user_id IS NOT NULL;
    PRINT 'Da tao unique index UQ_danhGia_san_user';
END
ELSE
    PRINT 'Index UQ_danhGia_san_user da co, bo qua';

/* ---------------------------------------------------------------------------
   3. Bao lai trang thai
   --------------------------------------------------------------------------- */
DECLARE @conLai INT, @soSanCoDanhGia INT;
SELECT @conLai = COUNT(*) FROM dbo.danhGia;
SELECT @soSanCoDanhGia = COUNT(DISTINCT san_id) FROM dbo.danhGia WHERE san_id IS NOT NULL;
PRINT 'danhGia con : ' + CAST(@conLai AS VARCHAR(10)) + ' dong, tren '
      + CAST(@soSanCoDanhGia AS VARCHAR(10)) + ' san';

IF EXISTS (SELECT 1 FROM dbo.danhGia WHERE soSao IS NULL OR soSao < 1 OR soSao > 5)
    PRINT 'CANH BAO: co dong soSao nam ngoai 1-5, diem trung binh se bi lech';
