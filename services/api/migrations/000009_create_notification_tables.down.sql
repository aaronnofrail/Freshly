-- 000009_create_notification_tables.down.sql
-- Reverse notification tables.

DROP TRIGGER IF EXISTS trg_device_tokens_set_updated_at ON device_tokens;
DROP TABLE IF EXISTS device_tokens;

DROP TRIGGER IF EXISTS trg_notification_preferences_set_updated_at ON notification_preferences;
DROP TABLE IF EXISTS notification_preferences;

DROP TABLE IF EXISTS notifications;
