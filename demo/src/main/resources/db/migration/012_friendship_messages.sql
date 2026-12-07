SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.friendship', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.friendship (
        id BIGINT IDENTITY PRIMARY KEY,
        user_low BIGINT NOT NULL REFERENCES dbo.users(id),
        user_high BIGINT NOT NULL REFERENCES dbo.users(id),
        requester_id BIGINT NOT NULL,
        accepted BIT NOT NULL DEFAULT 0,
        CONSTRAINT UQ_friendship_pair UNIQUE (user_low, user_high),
        CONSTRAINT CK_friendship_pair CHECK (user_low < user_high),
        CONSTRAINT CK_friendship_requester CHECK (requester_id IN (user_low, user_high))
    );
    CREATE INDEX IX_friendship_user_high ON dbo.friendship(user_high, user_low);
END;

IF OBJECT_ID(N'dbo.direct_message', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.direct_message (
        id BIGINT IDENTITY PRIMARY KEY,
        friendship_id BIGINT NOT NULL REFERENCES dbo.friendship(id),
        sender_id BIGINT NOT NULL REFERENCES dbo.users(id),
        client_id UNIQUEIDENTIFIER NOT NULL,
        body NVARCHAR(1000) NOT NULL,
        sent_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_direct_message_client UNIQUE (friendship_id, sender_id, client_id)
    );
    CREATE INDEX IX_direct_message_thread ON dbo.direct_message(friendship_id, id);
END;

COMMIT TRANSACTION;
