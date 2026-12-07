/* ============================================================================
   006 - Them 5 chu san va chia 20 san cua migration 005 cho ho
   ----------------------------------------------------------------------------
   Sau 005, ca 20 san moi deu chu_san_id = 1 vi bang chuSan chi co mot nguoi.
   Script nay them 5 chu san va chia moi nguoi 4 san, nhom theo khu vuc cho
   de hieu. 4 san goc (id 1-4) GIU NGUYEN chu san 1, khong bi script nay doi.

   MAT KHAU: ca 5 chu san dung cung mat khau voi cac tai khoan demo dang co
   trong DB, tuc "123456". Cot matKhau ben duoi da la hash BCrypt ($2a$10$)
   sinh bang DUNG BCryptPasswordEncoder ma SecurityConfig dung, va da tu
   verify lai bang encoder.matches truoc khi ghi vao day.

   KHONG dat plain text vao cot matKhau: app.security.migrate-plain-passwords
   dang = false nen PasswordMigrationRunner KHONG chay luc boot, plain text se
   khong bao gio duoc hash va ChuSanServiceImpl.login dung
   passwordEncoder.matches() nen se luon truot.

   Day la du lieu DEMO. Truoc khi dung that thi doi mat khau qua
   POST /api/chu-san/register hoac mot lan UPDATE rieng.

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/006_seed_chu_san.sql

   Script idempotent - chu san khop theo email, phan cong chi UPDATE dong con
   lech, nen chay lai nhieu lan khong doi gi them.

   Muon lui lai:
     UPDATE san SET chu_san_id = 1
       WHERE nameSan IN (SELECT nameSan FROM ... danh sach 20 san ...);
     DELETE FROM chuSan WHERE email IN
       ('binh@chusan.com','cuong@chusan.com','dung@chusan.com',
        'em@chusan.com','giang@chusan.com');
   ============================================================================ */

SET NOCOUNT ON;

/* ---------------------------------------------------------------------------
   1. Chu san
   --------------------------------------------------------------------------- */
DECLARE @chuSan TABLE (
    email    NVARCHAR(100) PRIMARY KEY,
    fullName NVARCHAR(100),
    phone    NVARCHAR(20),
    diaChi   NVARCHAR(200),
    matKhau  NVARCHAR(255)
);

INSERT INTO @chuSan (email, fullName, phone, diaChi, matKhau)
VALUES
    (N'binh@chusan.com', N'Tran Thi Binh', N'0911000001', N'Hoan Kiem, Ha Noi', '$2a$10$ALZ3Smlqc8uCZMnhyNceDeWhbNZSF.G88bVIB/KeOx9wEUKBvCjVa'),
    (N'cuong@chusan.com', N'Le Van Cuong', N'0911000002', N'Thanh Xuan, Ha Noi', '$2a$10$HMRYNssBfwrKGaJ6iKhI9ezfPh4kaCpVbQabyuKyC.MgQKJ.Qab0q'),
    (N'dung@chusan.com', N'Pham Thi Dung', N'0911000003', N'Long Bien, Ha Noi', '$2a$10$3fjnMzl5/CHVfNubKh1wrOzDJykFLPcGY79W8EGO4gcmE2mucydUu'),
    (N'em@chusan.com', N'Hoang Van Em', N'0911000004', N'Thanh Tri, Ha Noi', '$2a$10$qnvG2LhorD63p2nntFIWI.WVvoUcwYraoSl.2DumDgEvDipBl2Rmu'),
    (N'giang@chusan.com', N'Vu Thi Giang', N'0911000005', N'Son Tay, Ha Noi', '$2a$10$/kq/cSKUv3Fe48D6QKBBXO7UNs6nASaSsTjBj0mL2iNCfqxFm70jG');

INSERT INTO chuSan (fullName, phone, email, matKhau, diaChi, ngayTao)
SELECT c.fullName, c.phone, c.email, c.matKhau, c.diaChi, GETDATE()
FROM @chuSan c
WHERE NOT EXISTS (SELECT 1 FROM chuSan x WHERE x.email = c.email);

DECLARE @soChuSan INT;
SELECT @soChuSan = COUNT(*) FROM chuSan cs JOIN @chuSan c ON c.email = cs.email;
PRINT 'chuSan them    : ' + CAST(@soChuSan AS VARCHAR(10)) + ' / 5 nguoi';

/* ---------------------------------------------------------------------------
   2. Phan cong san -> chu san
       Khop theo nameSan chu khong theo id, vi id phu thuoc gia tri IDENTITY
       luc chay 005.
   --------------------------------------------------------------------------- */
DECLARE @phanCong TABLE (
    nameSan NVARCHAR(100) PRIMARY KEY,
    email   NVARCHAR(100)
);

INSERT INTO @phanCong (nameSan, email)
VALUES
    /* Tran Thi Binh - trung tam */
    (N'San Pickleball Hoan Kiem', N'binh@chusan.com'),
    (N'San Pickleball Ba Dinh', N'binh@chusan.com'),
    (N'San Pickleball Tay Ho', N'binh@chusan.com'),
    (N'San Pickleball Hai Ba Trung', N'binh@chusan.com'),
    /* Le Van Cuong - phia tay */
    (N'San Pickleball Thanh Xuan', N'cuong@chusan.com'),
    (N'San Pickleball Dong Da', N'cuong@chusan.com'),
    (N'San Pickleball Ha Dong', N'cuong@chusan.com'),
    (N'San Pickleball Hoai Duc', N'cuong@chusan.com'),
    /* Pham Thi Dung - bac va dong */
    (N'San Pickleball Long Bien', N'dung@chusan.com'),
    (N'San Pickleball Gia Lam', N'dung@chusan.com'),
    (N'San Pickleball Dong Anh', N'dung@chusan.com'),
    (N'San Pickleball Bac Tu Liem', N'dung@chusan.com'),
    /* Hoang Van Em - phia nam */
    (N'San Pickleball Thanh Tri', N'em@chusan.com'),
    (N'San Pickleball Phu Xuyen', N'em@chusan.com'),
    (N'San Pickleball Chuong My', N'em@chusan.com'),
    (N'San Pickleball Dan Phuong', N'em@chusan.com'),
    /* Vu Thi Giang - tay bac */
    (N'San Pickleball Son Tay', N'giang@chusan.com'),
    (N'San Pickleball Thach That', N'giang@chusan.com'),
    (N'San Pickleball Quoc Oai', N'giang@chusan.com'),
    (N'San Pickleball Me Linh', N'giang@chusan.com');

UPDATE s
SET s.chu_san_id = cs.id
FROM san s
JOIN @phanCong p ON p.nameSan = s.nameSan
JOIN chuSan cs   ON cs.email  = p.email
WHERE s.chu_san_id IS NULL OR s.chu_san_id <> cs.id;

DECLARE @soDaChia INT;
SELECT @soDaChia = COUNT(*)
FROM san s
JOIN @phanCong p ON p.nameSan = s.nameSan
JOIN chuSan cs   ON cs.email  = p.email AND cs.id = s.chu_san_id;
PRINT 'san da phan cong: ' + CAST(@soDaChia AS VARCHAR(10)) + ' / 20 san';

/* Canh bao neu co san trong danh sach phan cong ma khong tim thay trong bang
   san - nghia la 005 chua chay, hoac ten san bi doi. */
DECLARE @thieu INT;
SELECT @thieu = COUNT(*) FROM @phanCong p
WHERE NOT EXISTS (SELECT 1 FROM san s WHERE s.nameSan = p.nameSan);
IF @thieu > 0
    PRINT 'CANH BAO: ' + CAST(@thieu AS VARCHAR(10))
          + ' san trong danh sach khong co trong bang san (chay 005 chua?)';
