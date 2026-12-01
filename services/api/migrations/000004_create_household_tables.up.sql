-- 000004_create_household_tables.up.sql
-- Households, memberships, and invitations.

CREATE TABLE households (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name       TEXT NOT NULL,
    timezone   TEXT NOT NULL DEFAULT 'UTC',
    created_by UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    status     TEXT NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    deleted_at TIMESTAMPTZ,

    CONSTRAINT chk_households_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_households_timezone_nonempty CHECK (LENGTH(TRIM(timezone)) > 0),
    CONSTRAINT chk_households_status CHECK (status IN ('ACTIVE', 'ARCHIVED')),
    CONSTRAINT chk_households_deleted_at CHECK (status <> 'ACTIVE' OR deleted_at IS NULL)
);

CREATE TRIGGER trg_households_set_updated_at
    BEFORE UPDATE ON households
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE household_members (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    role         TEXT NOT NULL,
    status       TEXT NOT NULL DEFAULT 'ACTIVE',
    joined_at    TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT uq_household_members_household_id_user_id UNIQUE (household_id, user_id),
    CONSTRAINT chk_household_members_role CHECK (role IN ('OWNER', 'MEMBER')),
    CONSTRAINT chk_household_members_status CHECK (status IN ('ACTIVE', 'INVITED', 'LEFT', 'REMOVED'))
);

CREATE INDEX idx_household_members_user_id_status
    ON household_members (user_id, status);

CREATE INDEX idx_household_members_household_id_status
    ON household_members (household_id, status);

CREATE TRIGGER trg_household_members_set_updated_at
    BEFORE UPDATE ON household_members
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE household_invitations (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id          UUID NOT NULL REFERENCES households(id) ON DELETE CASCADE,
    invited_email         TEXT NOT NULL,
    invited_by            UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    role                  TEXT NOT NULL DEFAULT 'MEMBER',
    invitation_token_hash TEXT NOT NULL CONSTRAINT uq_household_invitations_token_hash UNIQUE,
    status                TEXT NOT NULL DEFAULT 'PENDING',
    expires_at            TIMESTAMPTZ NOT NULL,
    accepted_at           TIMESTAMPTZ,
    accepted_by           UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_household_invitations_email_lowercase CHECK (invited_email = LOWER(invited_email)),
    CONSTRAINT chk_household_invitations_email_nonempty CHECK (LENGTH(TRIM(invited_email)) > 0),
    CONSTRAINT chk_household_invitations_role CHECK (role IN ('OWNER', 'MEMBER')),
    CONSTRAINT chk_household_invitations_status CHECK (status IN ('PENDING', 'ACCEPTED', 'REJECTED', 'REVOKED', 'EXPIRED')),
    CONSTRAINT chk_household_invitations_accepted_at CHECK (status <> 'ACCEPTED' OR accepted_at IS NOT NULL),
    CONSTRAINT chk_household_invitations_token_hash_nonempty CHECK (LENGTH(TRIM(invitation_token_hash)) > 0)
);

CREATE INDEX idx_household_invitations_household_id_status
    ON household_invitations (household_id, status);

CREATE INDEX idx_household_invitations_invited_email_status
    ON household_invitations (invited_email, status);

CREATE TRIGGER trg_household_invitations_set_updated_at
    BEFORE UPDATE ON household_invitations
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
