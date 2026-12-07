SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.court_addon', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.court_addon (
        id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        club_id BIGINT NOT NULL REFERENCES dbo.san(id),
        name NVARCHAR(120) NOT NULL,
        category VARCHAR(20) NOT NULL
            CHECK (category IN ('DRINK', 'FOOD', 'EQUIPMENT', 'AMENITY', 'COMBO')),
        unit NVARCHAR(30) NOT NULL,
        unit_price INT NOT NULL CHECK (unit_price > 0),
        active BIT NOT NULL DEFAULT 1,
        CONSTRAINT UQ_court_addon_club_name UNIQUE (club_id, name)
    );
END;

IF OBJECT_ID(N'dbo.booking_addon', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.booking_addon (
        booking_id BIGINT NOT NULL REFERENCES dbo.booking(id) ON DELETE CASCADE,
        service_id BIGINT NOT NULL,
        name NVARCHAR(120) NOT NULL,
        unit NVARCHAR(30) NOT NULL,
        unit_price INT NOT NULL CHECK (unit_price > 0),
        quantity INT NOT NULL CHECK (quantity BETWEEN 1 AND 20),
        CONSTRAINT PK_booking_addon PRIMARY KEY (booking_id, service_id)
    );
END;

COMMIT TRANSACTION;
