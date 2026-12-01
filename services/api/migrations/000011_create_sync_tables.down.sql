-- 000011_create_sync_tables.down.sql
-- Reverse synchronization tables.

DROP TABLE IF EXISTS sync_operations;

DROP TRIGGER IF EXISTS trg_sync_devices_set_updated_at ON sync_devices;
DROP TABLE IF EXISTS sync_devices;
