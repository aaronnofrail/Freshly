-- 000002_create_users.down.sql
-- Reverse users table and updated_at trigger helper.

DROP TRIGGER IF EXISTS trg_users_set_updated_at ON users;
DROP TABLE IF EXISTS users;
DROP FUNCTION IF EXISTS set_updated_at();
