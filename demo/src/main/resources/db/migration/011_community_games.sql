SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.community_game', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_game (
        id BIGINT IDENTITY PRIMARY KEY,
        booking_detail_id BIGINT NOT NULL UNIQUE REFERENCES dbo.booking_detail(id) ON DELETE CASCADE,
        capacity INT NOT NULL CHECK (capacity BETWEEN 1 AND 20),
        note NVARCHAR(240) NOT NULL DEFAULT N'',
        closed BIT NOT NULL DEFAULT 0
    );
END;

IF OBJECT_ID(N'dbo.community_guest', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_guest (
        game_id BIGINT NOT NULL REFERENCES dbo.community_game(id) ON DELETE CASCADE,
        user_id BIGINT NOT NULL REFERENCES dbo.users(id),
        CONSTRAINT PK_community_guest PRIMARY KEY (game_id, user_id)
    );
    CREATE INDEX IX_community_guest_user ON dbo.community_guest(user_id, game_id);
END;

COMMIT TRANSACTION;
