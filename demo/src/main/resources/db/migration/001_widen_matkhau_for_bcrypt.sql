/* ============================================================================
   001 - Noi rong cot users.matKhau de chua duoc hash BCrypt
   ----------------------------------------------------------------------------
   Ly do: tu khi doi NoOpPasswordEncoder -> BCrypt, mat khau luu xuong DB la
   hash dai 60 ky tu. Cot users.matKhau truoc day la NVARCHAR(50) nen insert
   bi loi "String or binary data would be truncated".
   (Cot chuSan.matKhau da la NVARCHAR(255) nen khong can sua.)

   Du an CHUA dung Flyway/Liquibase nen file nay chay THU CONG mot lan:

     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/001_widen_matkhau_for_bcrypt.sql

   Script idempotent - chay lai nhieu lan khong sao.
   ============================================================================ */

IF EXISTS (
    SELECT 1
    FROM sys.columns
    WHERE object_id = OBJECT_ID('dbo.users')
      AND name = 'matKhau'
      AND max_length < 510          /* 510 bytes = NVARCHAR(255) */
)
BEGIN
    PRINT 'Dang noi rong users.matKhau -> NVARCHAR(255)...';
    ALTER TABLE dbo.users ALTER COLUMN matKhau NVARCHAR(255) NOT NULL;
    PRINT 'Xong.';
END
ELSE
BEGIN
    PRINT 'users.matKhau da du rong, bo qua.';
END
GO
