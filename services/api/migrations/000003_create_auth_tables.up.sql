-- 000003_create_auth_tables.up.sql
-- Authentication identities, sessions, email verification tokens, and password reset tokens.

CREATE TABLE auth_identities (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id          UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider         TEXT NOT NULL,
    provider_subject TEXT,
    secret_hash      TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT uq_auth_identities_user_id_provider UNIQUE (user_id, provider),
    CONSTRAINT chk_auth_identities_provider CHECK (provider IN ('EMAIL_PASSWORD', 'GOOGLE')),
    CONSTRAINT chk_auth_identities_provider_fields CHECK (
        (provider = 'EMAIL_PASSWORD' AND secret_hash IS NOT NULL AND LENGTH(TRIM(secret_hash)) > 0)
        OR (provider = 'GOOGLE' AND provider_subject IS NOT NULL AND LENGTH(TRIM(provider_subject)) > 0)
    )
);

CREATE UNIQUE INDEX idx_auth_identities_provider_provider_subject
    ON auth_identities (provider, provider_subject)
    WHERE provider_subject IS NOT NULL;

CREATE TRIGGER trg_auth_identities_set_updated_at
    BEFORE UPDATE ON auth_identities
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE user_sessions (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id            UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    refresh_token_hash TEXT NOT NULL CONSTRAINT uq_user_sessions_refresh_token_hash UNIQUE,
    device_name        TEXT,
    ip_address         TEXT,
    user_agent         TEXT,
    expires_at         TIMESTAMPTZ NOT NULL,
    revoked_at         TIMESTAMPTZ,
    last_used_at       TIMESTAMPTZ,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_user_sessions_refresh_token_hash_nonempty CHECK (LENGTH(TRIM(refresh_token_hash)) > 0)
);

CREATE INDEX idx_user_sessions_user_id_expires_at
    ON user_sessions (user_id, expires_at);

CREATE TRIGGER trg_user_sessions_set_updated_at
    BEFORE UPDATE ON user_sessions
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE email_verification_tokens (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL CONSTRAINT uq_email_verification_tokens_token_hash UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_email_verification_tokens_token_hash_nonempty CHECK (LENGTH(TRIM(token_hash)) > 0)
);

CREATE INDEX idx_email_verification_tokens_user_id_expires_at
    ON email_verification_tokens (user_id, expires_at);

CREATE TABLE password_reset_tokens (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL CONSTRAINT uq_password_reset_tokens_token_hash UNIQUE,
    expires_at TIMESTAMPTZ NOT NULL,
    used_at    TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_password_reset_tokens_token_hash_nonempty CHECK (LENGTH(TRIM(token_hash)) > 0)
);

CREATE INDEX idx_password_reset_tokens_user_id_expires_at
    ON password_reset_tokens (user_id, expires_at);
