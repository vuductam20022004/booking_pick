/* ============================================================================
   002 - Bang payment_transaction (thanh toan MoMo)
   ----------------------------------------------------------------------------
   Day la nguon su that ve viec mot don da tra tien hay chua.
   Bang booking KHONG bi thay doi gi.

   Du an dung spring.jpa.hibernate.ddl-auto=none nen Hibernate KHONG tu tao
   bang - phai chay file nay thu cong mot lan:

     sqlcmd -S localhost,1433 -U sa -P <pass> -d appDatSan -C ^
            -i src/main/resources/db/migration/002_create_payment_transaction.sql

   Script idempotent - chay lai nhieu lan khong sao.
   ============================================================================ */

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'payment_transaction')
BEGIN
    PRINT 'Dang tao bang payment_transaction...';

    CREATE TABLE dbo.payment_transaction (
        id              BIGINT IDENTITY(1,1)  NOT NULL,

        /* Ma don gui sang MoMo, dang BOOK_<bookingId>_<timestamp>.
           MoMo khong nhan orderId trung nen cot nay phai UNIQUE. */
        momo_order_id   NVARCHAR(100)         NOT NULL,
        momo_request_id NVARCHAR(100)         NOT NULL,

        /* Tach ra tu momo_order_id. NULL neu ma don khong dung dinh dang. */
        booking_id      BIGINT                NULL,

        amount          BIGINT                NOT NULL,

        /* PENDING | PAID | FAILED - khop enum com.example.demo.common.PaymentStatus */
        status          NVARCHAR(20)          NOT NULL CONSTRAINT DF_payment_status DEFAULT ('PENDING'),

        result_code     INT                   NULL,
        message         NVARCHAR(500)         NULL,
        momo_trans_id   NVARCHAR(50)          NULL,

        pay_url         NVARCHAR(1000)        NULL,
        deeplink        NVARCHAR(1000)        NULL,
        qr_code_url     NVARCHAR(1000)        NULL,

        created_at      DATETIME2(7)          NOT NULL CONSTRAINT DF_payment_created DEFAULT (SYSDATETIME()),
        updated_at      DATETIME2(7)          NOT NULL CONSTRAINT DF_payment_updated DEFAULT (SYSDATETIME()),

        CONSTRAINT PK_payment_transaction PRIMARY KEY CLUSTERED (id),
        CONSTRAINT UQ_payment_momo_order_id UNIQUE (momo_order_id)
    );

    /* check-status tra cuu theo momo_order_id (da co index tu UNIQUE),
       con index nay phuc vu man hinh xem lich su thanh toan theo don. */
    CREATE INDEX IX_payment_transaction_booking_id
        ON dbo.payment_transaction (booking_id);

    PRINT 'Xong.';
END
ELSE
BEGIN
    PRINT 'Bang payment_transaction da ton tai, bo qua.';
END
GO
