-- 000012_create_background_tables.down.sql
-- Reverse background processing tables.

DROP TRIGGER IF EXISTS trg_background_jobs_set_updated_at ON background_jobs;
DROP TABLE IF EXISTS background_jobs;

DROP TRIGGER IF EXISTS trg_outbox_events_set_updated_at ON outbox_events;
DROP TABLE IF EXISTS outbox_events;
