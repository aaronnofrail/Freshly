-- 000002_create_users.up.sql
-- Core user accounts and shared updated_at trigger helper.

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TABLE users (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email             TEXT NOT NULL CONSTRAINT uq_users_email UNIQUE,
    display_name      TEXT NOT NULL,
    avatar_url        TEXT,
    email_verified_at TIMESTAMPTZ,
    status            TEXT NOT NULL DEFAULT 'ACTIVE',
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at        TIMESTAMPTZ,

    CONSTRAINT chk_users_email_lowercase CHECK (email = LOWER(email)),
    CONSTRAINT chk_users_email_nonempty CHECK (LENGTH(TRIM(email)) > 0),
    CONSTRAINT chk_users_display_name_nonempty CHECK (LENGTH(TRIM(display_name)) > 0),
    CONSTRAINT chk_users_status CHECK (status IN ('ACTIVE', 'DEACTIVATED', 'DELETED')),
    CONSTRAINT chk_users_deleted_at CHECK (status <> 'DELETED' OR deleted_at IS NOT NULL)
);

CREATE TRIGGER trg_users_set_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
