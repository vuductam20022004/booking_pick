IF OBJECT_ID('dbo.booking_series', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.booking_series (
        series_id VARCHAR(36) NOT NULL PRIMARY KEY,
        user_id BIGINT NOT NULL,
        idempotency_key NVARCHAR(100) NOT NULL,
        request_hash CHAR(64) NOT NULL,
        receipt_json NVARCHAR(MAX) NOT NULL,
        created_at DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
        CONSTRAINT UQ_booking_series_request UNIQUE (user_id, idempotency_key)
    );
END;
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('dbo.booking') AND name = 'IX_booking_club_date')
BEGIN
    CREATE INDEX IX_booking_club_date ON dbo.booking (club_id, booking_date);
END;
