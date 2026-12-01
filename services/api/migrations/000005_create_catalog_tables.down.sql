-- 000005_create_catalog_tables.down.sql
-- Reverse food catalog tables.

DROP TRIGGER IF EXISTS trg_food_products_set_updated_at ON food_products;
DROP TABLE IF EXISTS food_products;

DROP TRIGGER IF EXISTS trg_food_categories_set_updated_at ON food_categories;
DROP TABLE IF EXISTS food_categories;

DROP TRIGGER IF EXISTS trg_measurement_units_set_updated_at ON measurement_units;
DROP TABLE IF EXISTS measurement_units;
