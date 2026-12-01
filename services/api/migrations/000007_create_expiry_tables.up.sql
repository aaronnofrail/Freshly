-- 000007_create_expiry_tables.up.sql
-- Versioned shelf-life reference rules and append-only expiry evaluation snapshots.

CREATE TABLE shelf_life_rules (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    food_product_id       UUID REFERENCES food_products(id) ON DELETE RESTRICT,
    category_id           UUID REFERENCES food_categories(id) ON DELETE RESTRICT,
    food_subtype          TEXT,
    storage_condition     TEXT NOT NULL,
    condition_requirement JSONB NOT NULL DEFAULT '{}'::jsonb,
    duration_value        INTEGER,
    duration_unit         TEXT,
    source_name           TEXT NOT NULL,
    source_url            TEXT,
    source_updated_at     DATE,
    evidence_status       TEXT NOT NULL DEFAULT 'VERIFIED',
    version               INTEGER NOT NULL DEFAULT 1,
    is_active             BOOLEAN NOT NULL DEFAULT TRUE,
    effective_from        TIMESTAMPTZ NOT NULL DEFAULT now(),
    effective_until       TIMESTAMPTZ,
    change_description    TEXT,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_shelf_life_rules_food_reference CHECK (
        food_product_id IS NOT NULL
        OR category_id IS NOT NULL
        OR (food_subtype IS NOT NULL AND LENGTH(TRIM(food_subtype)) > 0)
    ),
    CONSTRAINT chk_shelf_life_rules_storage_condition CHECK (
        storage_condition IN ('REFRIGERATED', 'FROZEN', 'ROOM_TEMPERATURE', 'PANTRY', 'OTHER')
    ),
    CONSTRAINT chk_shelf_life_rules_condition_requirement_object CHECK (jsonb_typeof(condition_requirement) = 'object'),
    CONSTRAINT chk_shelf_life_rules_duration_value_positive CHECK (duration_value IS NULL OR duration_value > 0),
    CONSTRAINT chk_shelf_life_rules_duration_pair CHECK (
        (duration_value IS NULL AND duration_unit IS NULL)
        OR (duration_value IS NOT NULL AND duration_unit IS NOT NULL)
    ),
    CONSTRAINT chk_shelf_life_rules_duration_unit CHECK (
        duration_unit IS NULL OR duration_unit IN ('HOURS', 'DAYS', 'WEEKS', 'MONTHS', 'YEARS')
    ),
    CONSTRAINT chk_shelf_life_rules_source_name_nonempty CHECK (LENGTH(TRIM(source_name)) > 0),
    CONSTRAINT chk_shelf_life_rules_evidence_status CHECK (
        evidence_status IN ('VERIFIED', 'REVIEW_PENDING', 'DEPRECATED')
    ),
    CONSTRAINT chk_shelf_life_rules_version_positive CHECK (version >= 1),
    CONSTRAINT chk_shelf_life_rules_effective_range CHECK (
        effective_until IS NULL OR effective_until > effective_from
    )
);

CREATE INDEX idx_shelf_life_rules_food_product_id_is_active
    ON shelf_life_rules (food_product_id, is_active);

CREATE INDEX idx_shelf_life_rules_category_id_is_active
    ON shelf_life_rules (category_id, is_active);

CREATE INDEX idx_shelf_life_rules_effective_from_effective_until
    ON shelf_life_rules (effective_from, effective_until);

CREATE TRIGGER trg_shelf_life_rules_set_updated_at
    BEFORE UPDATE ON shelf_life_rules
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE expiry_evaluations (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id        UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    inventory_item_id   UUID NOT NULL,
    evaluation_status   TEXT NOT NULL DEFAULT 'COMPLETED',
    priority            TEXT NOT NULL,
    date_basis          TEXT NOT NULL DEFAULT 'NONE',
    evaluated_date      DATE,
    explanation         TEXT NOT NULL,
    missing_information JSONB NOT NULL DEFAULT '[]'::jsonb,
    shelf_life_rule_id  UUID REFERENCES shelf_life_rules(id) ON DELETE RESTRICT,
    rule_version        INTEGER,
    input_snapshot      JSONB NOT NULL,
    evaluated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT fk_expiry_evaluations_item_household
        FOREIGN KEY (inventory_item_id, household_id)
        REFERENCES inventory_items(id, household_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_expiry_evaluations_status CHECK (evaluation_status IN ('COMPLETED', 'UNKNOWN')),
    CONSTRAINT chk_expiry_evaluations_priority CHECK (
        priority IN ('URGENT_ATTENTION', 'CONSUME_SOON', 'NORMAL', 'UNKNOWN')
    ),
    CONSTRAINT chk_expiry_evaluations_date_basis CHECK (
        date_basis IN ('PACKAGE_DATE', 'OPENED_AT', 'PURCHASE_DATE', 'PRODUCTION_DATE', 'ESTIMATED_SHELF_LIFE', 'NONE')
    ),
    CONSTRAINT chk_expiry_evaluations_explanation_nonempty CHECK (LENGTH(TRIM(explanation)) > 0),
    CONSTRAINT chk_expiry_evaluations_missing_info_array CHECK (jsonb_typeof(missing_information) = 'array'),
    CONSTRAINT chk_expiry_evaluations_input_snapshot_object CHECK (jsonb_typeof(input_snapshot) = 'object'),
    CONSTRAINT chk_expiry_evaluations_rule_version_pair CHECK (
        (shelf_life_rule_id IS NULL AND rule_version IS NULL)
        OR (shelf_life_rule_id IS NOT NULL AND rule_version IS NOT NULL AND rule_version >= 1)
    )
);

CREATE INDEX idx_expiry_evaluations_household_id_evaluated_at
    ON expiry_evaluations (household_id, evaluated_at DESC);

CREATE INDEX idx_expiry_evaluations_inventory_item_id_evaluated_at
    ON expiry_evaluations (inventory_item_id, evaluated_at DESC);

CREATE INDEX idx_expiry_evaluations_household_id_priority_evaluated_at
    ON expiry_evaluations (household_id, priority, evaluated_at DESC);

CREATE TRIGGER trg_expiry_evaluations_append_only
    BEFORE UPDATE OR DELETE ON expiry_evaluations
    FOR EACH ROW
    EXECUTE FUNCTION prevent_append_only_mutation();
