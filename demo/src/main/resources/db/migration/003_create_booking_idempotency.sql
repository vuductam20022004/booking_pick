/* ============================================================================
   003 - Bang booking_idempotency (chong tao don trung)
   ----------------------------------------------------------------------------
   Client sinh mot UUID cho moi lan bam "dat san" va gui qua header
   Idempotency-Key. Gui lai cung khoa -> nhan lai dung don cu thay vi tao don
   moi. Can thiet khi mat mang giua chung, hoac khi AI agent retry luc timeout.

   Chay thu cong mot lan:
     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/003_create_booking_idempotency.sql

   Script idempotent - chay lai nhieu lan khong sao.
   ============================================================================ */

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'booking_idempotency')
BEGIN
    PRINT 'Dang tao bang booking_idempotency...';

    CREATE TABLE dbo.booking_idempotency (
        /* Khoa do client sinh (UUID). La khoa chinh -> hai request cung khoa
           thi request thua se dinh loi trung va doc lai don cua request thang. */
        idempotency_key NVARCHAR(100)  NOT NULL,

        booking_id      BIGINT         NOT NULL,

        /* Chan user A dung lai khoa cua user B de doc don cua ho. */
        user_id         BIGINT         NOT NULL,

        created_at      DATETIME2(7)   NOT NULL
            CONSTRAINT DF_booking_idem_created DEFAULT (SYSDATETIME()),

        CONSTRAINT PK_booking_idempotency PRIMARY KEY CLUSTERED (idempotency_key)
    );

    CREATE INDEX IX_booking_idempotency_booking_id
        ON dbo.booking_idempotency (booking_id);

    PRINT 'Xong.';
END
ELSE
BEGIN
    PRINT 'Bang booking_idempotency da ton tai, bo qua.';
END
GO
