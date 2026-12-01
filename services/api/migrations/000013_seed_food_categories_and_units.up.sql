-- 000013_seed_food_categories_and_units.up.sql
-- Seed baseline measurement units and food categories without overwriting user-created data.

INSERT INTO measurement_units (code, name, dimension, base_unit_code, conversion_factor)
VALUES
    ('g',      'Gram',       'MASS',    NULL, NULL),
    ('ml',     'Milliliter', 'VOLUME',  NULL, NULL),
    ('piece',  'Piece',      'COUNT',   NULL, NULL),
    ('pack',   'Pack',       'PACKAGE', NULL, NULL),
    ('bottle', 'Bottle',     'PACKAGE', NULL, NULL),
    ('box',    'Box',        'PACKAGE', NULL, NULL)
ON CONFLICT (code) DO NOTHING;

INSERT INTO measurement_units (code, name, dimension, base_unit_code, conversion_factor)
VALUES
    ('kg', 'Kilogram', 'MASS',   'g',  1000.000000),
    ('L',  'Liter',    'VOLUME', 'ml', 1000.000000)
ON CONFLICT (code) DO NOTHING;

INSERT INTO food_categories (id, parent_id, slug, name, description, display_order, is_active)
VALUES
    ('10000000-0000-0000-0000-000000000001', NULL, 'dairy',         'Dairy',         'Milk, cheese, yogurt, butter, eggs, and dairy-based items', 10,  TRUE),
    ('10000000-0000-0000-0000-000000000002', NULL, 'meat',          'Meat',          'Fresh and processed beef, poultry, pork, and other meats',   20,  TRUE),
    ('10000000-0000-0000-0000-000000000003', NULL, 'seafood',       'Seafood',       'Fresh and chilled fish, shellfish, and seafood products',     30,  TRUE),
    ('10000000-0000-0000-0000-000000000004', NULL, 'vegetables',    'Vegetables',    'Fresh leafy greens, root vegetables, and herbs',              40,  TRUE),
    ('10000000-0000-0000-0000-000000000005', NULL, 'fruits',        'Fruits',        'Fresh whole and cut fruits',                                  50,  TRUE),
    ('10000000-0000-0000-0000-000000000006', NULL, 'grains',        'Grains',        'Rice, pasta, oats, flour, and dry grains',                    60,  TRUE),
    ('10000000-0000-0000-0000-000000000007', NULL, 'bakery',        'Bakery',        'Bread, pastries, tortillas, and baked goods',                 70,  TRUE),
    ('10000000-0000-0000-0000-000000000008', NULL, 'beverages',     'Beverages',     'Juices, coffee, tea, soft drinks, and bottled beverages',     80,  TRUE),
    ('10000000-0000-0000-0000-000000000009', NULL, 'frozen-food',   'Frozen Food',   'Frozen meals, vegetables, meats, and desserts',               90,  TRUE),
    ('10000000-0000-0000-0000-000000000010', NULL, 'packaged-food', 'Packaged Food', 'Canned goods, snacks, and shelf-stable packaged foods',       100, TRUE),
    ('10000000-0000-0000-0000-000000000011', NULL, 'condiments',    'Condiments',    'Sauces, dressings, oils, spices, and spreads',                110, TRUE),
    ('10000000-0000-0000-0000-000000000012', NULL, 'other',         'Other',         'Miscellaneous food items not covered by another category',    120, TRUE)
ON CONFLICT (slug) DO NOTHING;
