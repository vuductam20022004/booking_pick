-- Phase 4 (Owner Portal): Bo sung cac truong van hanh cho Chu san.
-- An toan chay lai nhieu lan (idempotent).

IF COL_LENGTH('dbo.danhGia', 'owner_reply') IS NULL
BEGIN
    ALTER TABLE dbo.danhGia ADD owner_reply NVARCHAR(1000) NULL;
END;
GO

IF COL_LENGTH('dbo.danhGia', 'owner_replied_at') IS NULL
BEGIN
    ALTER TABLE dbo.danhGia ADD owner_replied_at DATETIME2 NULL;
END;
GO

IF COL_LENGTH('dbo.booking', 'owner_note') IS NULL
BEGIN
    ALTER TABLE dbo.booking ADD owner_note NVARCHAR(500) NULL;
END;
GO

IF COL_LENGTH('dbo.booking', 'checked_in_at') IS NULL
BEGIN
    ALTER TABLE dbo.booking ADD checked_in_at DATETIME2 NULL;
END;
GO

IF COL_LENGTH('dbo.san', 'hotline') IS NULL
BEGIN
    ALTER TABLE dbo.san ADD hotline NVARCHAR(50) NULL;
END;
GO
