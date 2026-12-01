-- 000003_create_auth_tables.down.sql
-- Reverse authentication tables.

DROP TABLE IF EXISTS password_reset_tokens;
DROP TABLE IF EXISTS email_verification_tokens;

DROP TRIGGER IF EXISTS trg_user_sessions_set_updated_at ON user_sessions;
DROP TABLE IF EXISTS user_sessions;

DROP TRIGGER IF EXISTS trg_auth_identities_set_updated_at ON auth_identities;
DROP TABLE IF EXISTS auth_identities;
