-- Phase 1: Slot Hold TTL trên booking + bảng notification_outbox gửi FCM sau commit.
-- An toàn chạy lại nhiều lần (idempotent).

IF COL_LENGTH('dbo.booking', 'booking_status') IS NULL
BEGIN
    ALTER TABLE dbo.booking
        ADD booking_status NVARCHAR(30) NOT NULL
            CONSTRAINT DF_booking_status DEFAULT N'CONFIRMED';
END;
GO

IF COL_LENGTH('dbo.booking', 'expires_at') IS NULL
BEGIN
    ALTER TABLE dbo.booking
        ADD expires_at DATETIME2 NULL;
END;
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_booking_status_expires'
      AND object_id = OBJECT_ID('dbo.booking')
)
BEGIN
    CREATE INDEX IX_booking_status_expires
        ON dbo.booking (booking_status, expires_at);
END;
GO

IF OBJECT_ID('dbo.notification_outbox', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.notification_outbox (
        id BIGINT IDENTITY(1,1) PRIMARY KEY,
        user_id BIGINT NOT NULL,
        title NVARCHAR(255) NOT NULL,
        message NVARCHAR(1000) NOT NULL,
        type NVARCHAR(50) NOT NULL,
        related_id BIGINT NULL,
        status NVARCHAR(20) NOT NULL CONSTRAINT DF_notification_outbox_status DEFAULT N'PENDING',
        attempts INT NOT NULL CONSTRAINT DF_notification_outbox_attempts DEFAULT 0,
        next_retry_at DATETIME2 NOT NULL CONSTRAINT DF_notification_outbox_retry DEFAULT SYSUTCDATETIME(),
        last_error NVARCHAR(500) NULL,
        created_at DATETIME2 NOT NULL CONSTRAINT DF_notification_outbox_created DEFAULT SYSUTCDATETIME()
    );
    CREATE INDEX IX_notification_outbox_pending
        ON dbo.notification_outbox (status, next_retry_at);
END;
GO
