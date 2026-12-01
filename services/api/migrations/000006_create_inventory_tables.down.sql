-- 000006_create_inventory_tables.down.sql
-- Reverse inventory ledger, inventory items, storage locations, and append-only trigger helper.

DROP TRIGGER IF EXISTS trg_inventory_transactions_append_only ON inventory_transactions;
DROP TABLE IF EXISTS inventory_transactions;

DROP TRIGGER IF EXISTS trg_inventory_items_set_updated_at ON inventory_items;
DROP TABLE IF EXISTS inventory_items;

DROP TRIGGER IF EXISTS trg_storage_locations_set_updated_at ON storage_locations;
DROP TABLE IF EXISTS storage_locations;

DROP FUNCTION IF EXISTS prevent_append_only_mutation();
