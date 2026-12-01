-- 000006_create_inventory_tables.up.sql
-- Storage locations, inventory items, and append-only inventory transactions ledger.

CREATE OR REPLACE FUNCTION prevent_append_only_mutation()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION '% is append-only; % operations are not allowed', TG_TABLE_NAME, TG_OP
        USING ERRCODE = 'restrict_violation';
END;
$$ LANGUAGE plpgsql;

CREATE TABLE storage_locations (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    name         TEXT NOT NULL,
    storage_type TEXT NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    archived_at  TIMESTAMPTZ,

    CONSTRAINT uq_storage_locations_id_household_id UNIQUE (id, household_id),
    CONSTRAINT chk_storage_locations_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_storage_locations_storage_type CHECK (
        storage_type IN ('REFRIGERATED', 'FROZEN', 'ROOM_TEMPERATURE', 'PANTRY', 'OTHER')
    )
);

CREATE INDEX idx_storage_locations_household_id_archived_at
    ON storage_locations (household_id, archived_at);

CREATE TRIGGER trg_storage_locations_set_updated_at
    BEFORE UPDATE ON storage_locations
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE inventory_items (
    id                       UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id             UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    food_product_id          UUID REFERENCES food_products(id) ON DELETE RESTRICT,
    name                     TEXT NOT NULL,
    category_id              UUID NOT NULL REFERENCES food_categories(id) ON DELETE RESTRICT,
    quantity                 NUMERIC(12,3) NOT NULL,
    unit_code                TEXT NOT NULL REFERENCES measurement_units(code) ON DELETE RESTRICT,
    storage_location_id      UUID,
    purchase_date            DATE,
    package_date             DATE,
    package_date_type        TEXT NOT NULL DEFAULT 'UNKNOWN',
    opened_at                TIMESTAMPTZ,
    estimated_shelf_life_end DATE,
    notes                    TEXT,
    status                   TEXT NOT NULL DEFAULT 'ACTIVE',
    version                  INTEGER NOT NULL DEFAULT 1,
    created_by               UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    created_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
    archived_at              TIMESTAMPTZ,

    CONSTRAINT uq_inventory_items_id_household_id UNIQUE (id, household_id),
    CONSTRAINT fk_inventory_items_storage_location_household
        FOREIGN KEY (storage_location_id, household_id)
        REFERENCES storage_locations(id, household_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_inventory_items_name_nonempty CHECK (LENGTH(TRIM(name)) > 0),
    CONSTRAINT chk_inventory_items_quantity_nonnegative CHECK (quantity >= 0),
    CONSTRAINT chk_inventory_items_package_date_type CHECK (
        package_date_type IN ('EXPIRATION', 'BEST_BEFORE', 'USE_BY', 'PRODUCTION', 'PACKED_ON', 'UNKNOWN')
    ),
    CONSTRAINT chk_inventory_items_status CHECK (status IN ('ACTIVE', 'DEPLETED', 'ARCHIVED')),
    CONSTRAINT chk_inventory_items_status_quantity CHECK (
        (status = 'DEPLETED' AND quantity = 0)
        OR (status = 'ACTIVE' AND quantity > 0)
        OR (status = 'ARCHIVED')
    ),
    CONSTRAINT chk_inventory_items_version_positive CHECK (version >= 1)
);

CREATE INDEX idx_inventory_items_household_id_status
    ON inventory_items (household_id, status);

CREATE INDEX idx_inventory_items_household_id_category_id
    ON inventory_items (household_id, category_id);

CREATE INDEX idx_inventory_items_household_id_updated_at
    ON inventory_items (household_id, updated_at);

CREATE INDEX idx_inventory_items_storage_location_id_household_id
    ON inventory_items (storage_location_id, household_id);

CREATE INDEX idx_inventory_items_food_product_id
    ON inventory_items (food_product_id);

CREATE TRIGGER trg_inventory_items_set_updated_at
    BEFORE UPDATE ON inventory_items
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE inventory_transactions (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id      UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    inventory_item_id UUID NOT NULL,
    transaction_type  TEXT NOT NULL,
    quantity_delta    NUMERIC(12,3) NOT NULL,
    quantity_before   NUMERIC(12,3) NOT NULL,
    quantity_after    NUMERIC(12,3) NOT NULL,
    reason            TEXT,
    metadata          JSONB NOT NULL DEFAULT '{}'::jsonb,
    actor_user_id     UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    idempotency_key   TEXT NOT NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT fk_inventory_transactions_item_household
        FOREIGN KEY (inventory_item_id, household_id)
        REFERENCES inventory_items(id, household_id)
        ON DELETE RESTRICT,
    CONSTRAINT uq_inventory_transactions_household_id_idempotency_key
        UNIQUE (household_id, idempotency_key),
    CONSTRAINT chk_inventory_transactions_idempotency_key_nonempty CHECK (LENGTH(TRIM(idempotency_key)) > 0),
    CONSTRAINT chk_inventory_transactions_type CHECK (
        transaction_type IN ('INITIAL_STOCK', 'CONSUMED', 'WASTED', 'ADJUSTED', 'RESTOCKED')
    ),
    CONSTRAINT chk_inventory_transactions_quantity_before CHECK (quantity_before >= 0),
    CONSTRAINT chk_inventory_transactions_quantity_after CHECK (quantity_after >= 0),
    CONSTRAINT chk_inventory_transactions_quantity_delta_nonzero CHECK (quantity_delta <> 0),
    CONSTRAINT chk_inventory_transactions_quantity_equation CHECK (quantity_before + quantity_delta = quantity_after),
    CONSTRAINT chk_inventory_transactions_delta_sign CHECK (
        (transaction_type IN ('INITIAL_STOCK', 'RESTOCKED') AND quantity_delta > 0)
        OR (transaction_type IN ('CONSUMED', 'WASTED') AND quantity_delta < 0)
        OR (transaction_type = 'ADJUSTED')
    ),
    CONSTRAINT chk_inventory_transactions_initial_stock_before CHECK (
        transaction_type <> 'INITIAL_STOCK' OR quantity_before = 0
    ),
    CONSTRAINT chk_inventory_transactions_waste_reason CHECK (
        (transaction_type = 'WASTED' AND reason IN ('EXPIRED', 'QUALITY_DETERIORATION', 'LEFTOVER', 'DAMAGED', 'OTHER', 'UNKNOWN'))
        OR (transaction_type <> 'WASTED')
    ),
    CONSTRAINT chk_inventory_transactions_metadata_object CHECK (jsonb_typeof(metadata) = 'object')
);

CREATE INDEX idx_inventory_transactions_household_id_created_at
    ON inventory_transactions (household_id, created_at DESC);

CREATE INDEX idx_inventory_transactions_inventory_item_id_created_at
    ON inventory_transactions (inventory_item_id, created_at DESC);

CREATE INDEX idx_inventory_transactions_household_id_type_created_at
    ON inventory_transactions (household_id, transaction_type, created_at DESC);

CREATE TRIGGER trg_inventory_transactions_append_only
    BEFORE UPDATE OR DELETE ON inventory_transactions
    FOR EACH ROW
    EXECUTE FUNCTION prevent_append_only_mutation();
