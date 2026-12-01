-- 000005_create_catalog_tables.up.sql
-- Global food catalog: measurement units, food categories, and food products.

CREATE TABLE measurement_units (
    code              TEXT PRIMARY KEY,
    name              TEXT NOT NULL,
    dimension         TEXT NOT NULL,
    base_unit_code    TEXT REFERENCES measurement_units(code) ON DELETE RESTRICT,
    conversion_factor NUMERIC(18,6),
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_measurement_units_code_nonempty CHECK (LENGTH(TRIM(code)) > 0),
    CONSTRAINT chk_measurement_units_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_measurement_units_dimension CHECK (dimension IN ('MASS', 'VOLUME', 'COUNT', 'PACKAGE')),
    CONSTRAINT chk_measurement_units_conversion_factor CHECK (conversion_factor IS NULL OR conversion_factor > 0),
    CONSTRAINT chk_measurement_units_conversion_pair CHECK (
        (base_unit_code IS NULL AND conversion_factor IS NULL)
        OR (base_unit_code IS NOT NULL AND conversion_factor IS NOT NULL)
    )
);

CREATE TRIGGER trg_measurement_units_set_updated_at
    BEFORE UPDATE ON measurement_units
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE food_categories (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    parent_id     UUID REFERENCES food_categories(id) ON DELETE RESTRICT,
    slug          TEXT NOT NULL CONSTRAINT uq_food_categories_slug UNIQUE,
    name          TEXT NOT NULL,
    description   TEXT,
    display_order INTEGER NOT NULL DEFAULT 0,
    is_active     BOOLEAN NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_food_categories_slug_nonempty CHECK (LENGTH(TRIM(slug)) > 0),
    CONSTRAINT chk_food_categories_slug_lowercase CHECK (slug = LOWER(slug)),
    CONSTRAINT chk_food_categories_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_food_categories_no_self_parent CHECK (parent_id IS NULL OR parent_id <> id)
);

CREATE INDEX idx_food_categories_parent_id
    ON food_categories (parent_id);

CREATE TRIGGER trg_food_categories_set_updated_at
    BEFORE UPDATE ON food_categories
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE food_products (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    category_id       UUID NOT NULL REFERENCES food_categories(id) ON DELETE RESTRICT,
    name              TEXT NOT NULL,
    brand             TEXT,
    description       TEXT,
    default_unit_code TEXT REFERENCES measurement_units(code) ON DELETE RESTRICT,
    metadata          JSONB NOT NULL DEFAULT '{}'::jsonb,
    status            TEXT NOT NULL DEFAULT 'ACTIVE',
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_food_products_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_food_products_status CHECK (status IN ('ACTIVE', 'INACTIVE', 'ARCHIVED')),
    CONSTRAINT chk_food_products_metadata_object CHECK (jsonb_typeof(metadata) = 'object')
);

CREATE INDEX idx_food_products_category_id_status
    ON food_products (category_id, status);

CREATE INDEX idx_food_products_name
    ON food_products (name);

CREATE INDEX idx_food_products_default_unit_code
    ON food_products (default_unit_code);

CREATE TRIGGER trg_food_products_set_updated_at
    BEFORE UPDATE ON food_products
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
