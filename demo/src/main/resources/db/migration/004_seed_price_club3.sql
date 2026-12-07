/* ============================================================================
   004 - Bang gia cho club 3 (San Pickleball Hoang Mai)
   ----------------------------------------------------------------------------
   Club 3 truoc day KHONG dat duoc san: no khong he co dong nao trong sanField,
   nen cung khong co dong nao trong timeSlot. Truoc khi server tu tinh lai gia
   thi dieu nay bi che lap vi don luu theo gia client gui len; tu khi
   BookingServiceImpl goi IPricingService thi moi don vao club 3 bi tu choi
   400 PRICE_NOT_CONFIGURED.

   Script lam 2 viec:
     1) Them san con cho club 3 - lay y nguyen danh sach cua club 1
        (A1-A4, V1-V4). timeSlot.sanFieldId co khoa ngoai tro ve sanField nen
        khong the them bang gia truoc buoc nay.
     2) Copy bang gia cua club 1 sang club 3 theo tung san con + tung khung gio.
        CO TINH doc gia tu club 1 thay vi viet cung so tien, de dung nghia
        "theo mau cua club 1" va khong lech khi club 1 doi gia truoc do.

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/004_seed_price_club3.sql

   Script idempotent - chay lai nhieu lan khong them trung.

   Muon lui lai:
     DELETE ts FROM dbo.timeSlot ts
       JOIN dbo.sanField sf ON sf.sanFieldId = ts.sanFieldId WHERE sf.sanId = 3;
     DELETE FROM dbo.sanField WHERE sanId = 3;
   ============================================================================ */

SET NOCOUNT ON;

/* ---------------------------------------------------------------------------
   1. San con cua club 3
   --------------------------------------------------------------------------- */
INSERT INTO dbo.sanField (sanId, fieldId)
SELECT 3, f.fieldId
FROM dbo.field f
WHERE f.FieldName IN ('A1', 'A2', 'A3', 'A4', 'V1', 'V2', 'V3', 'V4')
  AND NOT EXISTS (
        SELECT 1 FROM dbo.sanField sf
        WHERE sf.sanId = 3 AND sf.fieldId = f.fieldId
  );

DECLARE @soSanCon INT;
SELECT @soSanCon = COUNT(*) FROM dbo.sanField WHERE sanId = 3;
PRINT 'sanField cho club 3: ' + CAST(@soSanCon AS VARCHAR(10)) + ' dong';

/* ---------------------------------------------------------------------------
   2. Bang gia, copy tu club 1 theo tung san con
   --------------------------------------------------------------------------- */
INSERT INTO dbo.timeSlot (sanFieldId, timeRange, price)
SELECT sf3.sanFieldId, ts1.timeRange, ts1.price
FROM dbo.sanField sf3
JOIN dbo.sanField sf1
       ON sf1.sanId = 1
      AND sf1.fieldId = sf3.fieldId
JOIN dbo.timeSlot ts1
       ON ts1.sanFieldId = sf1.sanFieldId
WHERE sf3.sanId = 3
  AND NOT EXISTS (
        SELECT 1 FROM dbo.timeSlot ts3
        WHERE ts3.sanFieldId = sf3.sanFieldId
          AND ts3.timeRange  = ts1.timeRange
  );

DECLARE @soDongGia INT;
SELECT @soDongGia = COUNT(*)
FROM dbo.timeSlot ts
JOIN dbo.sanField sf ON sf.sanFieldId = ts.sanFieldId
WHERE sf.sanId = 3;
PRINT 'timeSlot cho club 3: ' + CAST(@soDongGia AS VARCHAR(10)) + ' dong';
