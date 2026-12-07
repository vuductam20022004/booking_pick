SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.community_group', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_group (
        id BIGINT IDENTITY PRIMARY KEY,
        owner_id BIGINT NOT NULL REFERENCES dbo.users(id),
        created_by BIGINT NOT NULL REFERENCES dbo.users(id),
        client_id UNIQUEIDENTIFIER NOT NULL,
        name NVARCHAR(80) NOT NULL,
        description NVARCHAR(300) NOT NULL,
        region NVARCHAR(80) NOT NULL,
        visibility VARCHAR(7) NOT NULL CHECK (visibility IN ('PUBLIC', 'PRIVATE')),
        message_version BIGINT NOT NULL DEFAULT 0,
        CONSTRAINT UQ_community_group_creation UNIQUE (created_by, client_id)
    );
    CREATE INDEX IX_community_group_discovery ON dbo.community_group(visibility, id);
END;

IF OBJECT_ID(N'dbo.community_group_member', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_group_member (
        group_id BIGINT NOT NULL REFERENCES dbo.community_group(id),
        user_id BIGINT NOT NULL REFERENCES dbo.users(id),
        state VARCHAR(7) NOT NULL CHECK (state IN ('ACTIVE', 'LEFT', 'REMOVED')),
        invited BIT NOT NULL DEFAULT 0,
        CONSTRAINT PK_community_group_member PRIMARY KEY (group_id, user_id),
        CONSTRAINT CK_community_group_pending CHECK (state <> 'ACTIVE' OR invited = 0)
    );
    CREATE INDEX IX_community_group_member_user ON dbo.community_group_member(user_id, group_id)
        INCLUDE (state, invited);
END;

IF OBJECT_ID(N'dbo.community_group_message', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.community_group_message (
        id BIGINT IDENTITY PRIMARY KEY,
        group_id BIGINT NOT NULL REFERENCES dbo.community_group(id),
        sender_id BIGINT NOT NULL REFERENCES dbo.users(id),
        client_id UNIQUEIDENTIFIER NOT NULL,
        revision BIGINT NOT NULL,
        body NVARCHAR(1000) NOT NULL,
        sent_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
        hidden BIT NOT NULL DEFAULT 0,
        CONSTRAINT UQ_community_group_message_client UNIQUE (group_id, sender_id, client_id),
        CONSTRAINT UQ_community_group_message_revision UNIQUE (group_id, revision)
    );
    CREATE INDEX IX_community_group_message_history ON dbo.community_group_message(group_id, id);
END;

COMMIT TRANSACTION;
