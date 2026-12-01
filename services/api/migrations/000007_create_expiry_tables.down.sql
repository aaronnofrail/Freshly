-- 000007_create_expiry_tables.down.sql
-- Reverse expiry evaluations and shelf-life rules.

DROP TRIGGER IF EXISTS trg_expiry_evaluations_append_only ON expiry_evaluations;
DROP TABLE IF EXISTS expiry_evaluations;

DROP TRIGGER IF EXISTS trg_shelf_life_rules_set_updated_at ON shelf_life_rules;
DROP TABLE IF EXISTS shelf_life_rules;
