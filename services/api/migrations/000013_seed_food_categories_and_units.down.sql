-- 000013_seed_food_categories_and_units.down.sql
-- Delete only unreferenced seeded food categories and measurement units.

DELETE FROM food_categories fc
WHERE fc.slug IN (
    'dairy',
    'meat',
    'seafood',
    'vegetables',
    'fruits',
    'grains',
    'bakery',
    'beverages',
    'frozen-food',
    'packaged-food',
    'condiments',
    'other'
)
  AND NOT EXISTS (SELECT 1 FROM food_categories child WHERE child.parent_id = fc.id)
  AND NOT EXISTS (SELECT 1 FROM food_products fp WHERE fp.category_id = fc.id)
  AND NOT EXISTS (SELECT 1 FROM inventory_items ii WHERE ii.category_id = fc.id)
  AND NOT EXISTS (SELECT 1 FROM shelf_life_rules slr WHERE slr.category_id = fc.id);

-- Delete derived units first so base units become unreferenced when safe.
DELETE FROM measurement_units mu
WHERE mu.code IN ('kg', 'L')
  AND NOT EXISTS (SELECT 1 FROM measurement_units mu2 WHERE mu2.base_unit_code = mu.code AND mu2.code <> mu.code)
  AND NOT EXISTS (SELECT 1 FROM food_products fp WHERE fp.default_unit_code = mu.code)
  AND NOT EXISTS (SELECT 1 FROM inventory_items ii WHERE ii.unit_code = mu.code);

DELETE FROM measurement_units mu
WHERE mu.code IN ('g', 'ml', 'piece', 'pack', 'bottle', 'box')
  AND NOT EXISTS (SELECT 1 FROM measurement_units mu2 WHERE mu2.base_unit_code = mu.code AND mu2.code <> mu.code)
  AND NOT EXISTS (SELECT 1 FROM food_products fp WHERE fp.default_unit_code = mu.code)
  AND NOT EXISTS (SELECT 1 FROM inventory_items ii WHERE ii.unit_code = mu.code);
