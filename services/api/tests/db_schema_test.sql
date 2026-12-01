-- Freshly Database Schema, Constraint, Ledger, and RLS Verification Suite
-- Target database: freshly_test (post migrations 000001 through 000015)
-- Wrapped in BEGIN ... ROLLBACK so freshly_test remains in a clean migrated+seeded state.

\set ON_ERROR_STOP on

BEGIN;

-- ============================================================================
-- 1. Seed Data Verification
-- ============================================================================
DO $$
DECLARE
    v_cat_count  INTEGER;
    v_unit_count INTEGER;
    v_rule_count INTEGER;
    v_missing_units INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_cat_count FROM food_categories;
    IF v_cat_count < 11 THEN
        RAISE EXCEPTION 'FAIL: expected food_categories >= 11, got %', v_cat_count;
    END IF;

    SELECT COUNT(*) INTO v_unit_count FROM measurement_units;
    IF v_unit_count <> 8 THEN
        RAISE EXCEPTION 'FAIL: expected measurement_units = 8, got %', v_unit_count;
    END IF;

    SELECT COUNT(*) INTO v_missing_units
    FROM (VALUES ('g'), ('kg'), ('ml'), ('L'), ('piece'), ('pack'), ('bottle'), ('box')) AS expected(code)
    LEFT JOIN measurement_units mu ON mu.code = expected.code
    WHERE mu.code IS NULL;

    IF v_missing_units <> 0 THEN
        RAISE EXCEPTION 'FAIL: missing % expected measurement unit code(s)', v_missing_units;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM measurement_units
        WHERE code = 'kg' AND dimension = 'MASS' AND base_unit_code = 'g' AND conversion_factor = 1000.000000
    ) THEN
        RAISE EXCEPTION 'FAIL: kg conversion to g is missing or invalid';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM measurement_units
        WHERE code = 'L' AND dimension = 'VOLUME' AND base_unit_code = 'ml' AND conversion_factor = 1000.000000
    ) THEN
        RAISE EXCEPTION 'FAIL: L conversion to ml is missing or invalid';
    END IF;

    SELECT COUNT(*) INTO v_rule_count
    FROM shelf_life_rules
    WHERE is_active = TRUE AND evidence_status = 'VERIFIED';

    IF v_rule_count < 1 THEN
        RAISE EXCEPTION 'FAIL: expected seeded active VERIFIED shelf_life_rules >= 1, got %', v_rule_count;
    END IF;

    RAISE NOTICE 'PASS: Seed counts verified (food_categories=%, measurement_units=%, shelf_life_rules=%)',
        v_cat_count, v_unit_count, v_rule_count;
END $$;

-- ============================================================================
-- 2. Fixture Setup (Rolled Back at End of Suite)
-- ============================================================================
INSERT INTO users (id, email, display_name, status)
VALUES
    ('aaaaaaaa-1111-1111-1111-111111111111', 'usera.qa@example.com', 'User A', 'ACTIVE'),
    ('bbbbbbbb-2222-2222-2222-222222222222', 'userb.qa@example.com', 'User B', 'ACTIVE');

INSERT INTO households (id, name, timezone, created_by, status)
VALUES
    ('11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Household A', 'UTC', 'aaaaaaaa-1111-1111-1111-111111111111', 'ACTIVE'),
    ('22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Household B', 'UTC', 'bbbbbbbb-2222-2222-2222-222222222222', 'ACTIVE');

INSERT INTO household_members (id, household_id, user_id, role, status, joined_at)
VALUES
    ('33333333-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'aaaaaaaa-1111-1111-1111-111111111111', 'OWNER', 'ACTIVE', now()),
    ('33333333-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'bbbbbbbb-2222-2222-2222-222222222222', 'OWNER', 'ACTIVE', now());

INSERT INTO storage_locations (id, household_id, name, storage_type)
VALUES
    ('44444444-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Fridge A', 'REFRIGERATED'),
    ('44444444-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Fridge B', 'REFRIGERATED');

INSERT INTO inventory_items (
    id, household_id, name, category_id, quantity, unit_code,
    storage_location_id, package_date, package_date_type, status, created_by
)
VALUES
    (
        '55555555-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'Whole Milk A',
        '10000000-0000-0000-0000-000000000001',
        2.000,
        'L',
        '44444444-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        NULL,
        'UNKNOWN',
        'ACTIVE',
        'aaaaaaaa-1111-1111-1111-111111111111'
    ),
    (
        '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'Whole Milk B',
        '10000000-0000-0000-0000-000000000001',
        3.000,
        'L',
        '44444444-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        NULL,
        'UNKNOWN',
        'ACTIVE',
        'bbbbbbbb-2222-2222-2222-222222222222'
    );

INSERT INTO inventory_transactions (
    id, household_id, inventory_item_id, transaction_type,
    quantity_delta, quantity_before, quantity_after,
    reason, actor_user_id, idempotency_key
)
VALUES
    (
        '66666666-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '55555555-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'INITIAL_STOCK',
        2.000, 0.000, 2.000,
        NULL,
        'aaaaaaaa-1111-1111-1111-111111111111',
        'idem-a-1'
    ),
    (
        '66666666-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'INITIAL_STOCK',
        3.000, 0.000, 3.000,
        NULL,
        'bbbbbbbb-2222-2222-2222-222222222222',
        'idem-b-1'
    );

INSERT INTO expiry_evaluations (
    id, household_id, inventory_item_id, evaluation_status, priority,
    date_basis, evaluated_date, explanation, missing_information,
    shelf_life_rule_id, rule_version, input_snapshot
)
VALUES
    (
        '77777777-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '55555555-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'UNKNOWN',
        'UNKNOWN',
        'NONE',
        NULL,
        'Insufficient package date evidence; cannot determine expiry date safely.',
        '["package_date"]'::jsonb,
        NULL,
        NULL,
        '{"package_date_type":"UNKNOWN"}'::jsonb
    ),
    (
        '77777777-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'COMPLETED',
        'NORMAL',
        'ESTIMATED_SHELF_LIFE',
        CURRENT_DATE + 7,
        'Estimated from baseline dairy rule.',
        '[]'::jsonb,
        '20000000-0000-0000-0000-000000000001',
        1,
        '{"storage_condition":"REFRIGERATED"}'::jsonb
    );

INSERT INTO scan_jobs (
    id, household_id, requested_by, status, confirmed_inventory_item_id
)
VALUES
    (
        '88888888-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'aaaaaaaa-1111-1111-1111-111111111111',
        'REVIEW_REQUIRED',
        NULL
    ),
    (
        '88888888-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'bbbbbbbb-2222-2222-2222-222222222222',
        'REVIEW_REQUIRED',
        NULL
    );

INSERT INTO scan_results (
    id, household_id, scan_job_id, candidate_name, candidate_date_type,
    confidence, uncertain_fields
)
VALUES
    (
        '99999999-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '88888888-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'Organic Milk',
        'UNKNOWN',
        0.7200,
        '["package_date"]'::jsonb
    ),
    (
        '99999999-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '88888888-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'Eggs',
        'BEST_BEFORE',
        0.8500,
        '[]'::jsonb
    );

INSERT INTO notifications (
    id, user_id, household_id, notification_type, title, message
)
VALUES
    (
        'abababab-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'aaaaaaaa-1111-1111-1111-111111111111',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'SYSTEM',
        'Welcome A',
        'Notification for User A'
    ),
    (
        'abababab-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'bbbbbbbb-2222-2222-2222-222222222222',
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'SYSTEM',
        'Welcome B',
        'Notification for User B'
    );

-- ============================================================================
-- 3. Composite Household Foreign Keys (Cross-Household Reference Prevention)
-- ============================================================================
DO $$
BEGIN
    -- 3a. inventory_items in Household A referencing storage_location in Household B
    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code,
            storage_location_id, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'Cross-Household Storage Item',
            '10000000-0000-0000-0000-000000000001',
            1.000,
            'piece',
            '44444444-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: inventory_items allowed cross-household storage_location_id';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    -- 3b. storage_locations has UNIQUE (id, household_id) and household_id FK to households
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.table_constraints
        WHERE table_schema = 'public'
          AND table_name = 'storage_locations'
          AND constraint_name = 'uq_storage_locations_id_household_id'
          AND constraint_type = 'UNIQUE'
    ) THEN
        RAISE EXCEPTION 'FAIL: storage_locations missing composite unique key uq_storage_locations_id_household_id';
    END IF;

    -- 3c. inventory_transactions in Household A referencing inventory_item in Household B
    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'ADJUSTED',
            1.000, 3.000, 4.000,
            'aaaaaaaa-1111-1111-1111-111111111111',
            'cross-hh-tx-1'
        );
        RAISE EXCEPTION 'FAIL: inventory_transactions allowed cross-household inventory_item_id';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    -- 3d. expiry_evaluations in Household A referencing inventory_item in Household B
    BEGIN
        INSERT INTO expiry_evaluations (
            household_id, inventory_item_id, evaluation_status, priority,
            date_basis, explanation, input_snapshot
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'UNKNOWN', 'UNKNOWN', 'NONE',
            'Cross-household probe', '{}'::jsonb
        );
        RAISE EXCEPTION 'FAIL: expiry_evaluations allowed cross-household inventory_item_id';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    -- 3e. scan_jobs in Household A referencing confirmed_inventory_item_id in Household B
    BEGIN
        INSERT INTO scan_jobs (
            household_id, requested_by, status, confirmed_inventory_item_id
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'aaaaaaaa-1111-1111-1111-111111111111',
            'CONFIRMED',
            '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb'
        );
        RAISE EXCEPTION 'FAIL: scan_jobs allowed cross-household confirmed_inventory_item_id';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    -- 3f. scan_results in Household A referencing scan_job_id in Household B
    BEGIN
        INSERT INTO scan_results (
            household_id, scan_job_id, candidate_name
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            '88888888-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'Cross-household scan result'
        );
        RAISE EXCEPTION 'FAIL: scan_results allowed cross-household scan_job_id';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    RAISE NOTICE 'PASS: Composite household foreign keys prevent cross-household references';
END $$;

-- ============================================================================
-- 4. Append-Only Ledger Verification (Trigger-Level)
-- ============================================================================
DO $$
BEGIN
    BEGIN
        UPDATE inventory_transactions
        SET reason = 'OTHER'
        WHERE id = '66666666-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
        RAISE EXCEPTION 'FAIL: UPDATE on inventory_transactions unexpectedly succeeded';
    EXCEPTION WHEN restrict_violation THEN
        NULL;
    END;

    BEGIN
        DELETE FROM inventory_transactions
        WHERE id = '66666666-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
        RAISE EXCEPTION 'FAIL: DELETE on inventory_transactions unexpectedly succeeded';
    EXCEPTION WHEN restrict_violation THEN
        NULL;
    END;

    BEGIN
        UPDATE expiry_evaluations
        SET priority = 'NORMAL'
        WHERE id = '77777777-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
        RAISE EXCEPTION 'FAIL: UPDATE on expiry_evaluations unexpectedly succeeded';
    EXCEPTION WHEN restrict_violation THEN
        NULL;
    END;

    BEGIN
        DELETE FROM expiry_evaluations
        WHERE id = '77777777-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
        RAISE EXCEPTION 'FAIL: DELETE on expiry_evaluations unexpectedly succeeded';
    EXCEPTION WHEN restrict_violation THEN
        NULL;
    END;

    RAISE NOTICE 'PASS: Append-only triggers block UPDATE and DELETE on inventory_transactions and expiry_evaluations';
END $$;

-- ============================================================================
-- 5. Check Constraints Verification
-- ============================================================================
DO $$
DECLARE
    v_item_id UUID;
    v_reason  TEXT;
    v_dtype   TEXT;
BEGIN
    -- 5a. Negative inventory quantity rejected
    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Neg Item',
            '10000000-0000-0000-0000-000000000001', -0.001, 'g', 'ARCHIVED',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: negative quantity was allowed on inventory_items';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    -- 5b. Status/quantity consistency (ACTIVE requires > 0; DEPLETED requires = 0; ARCHIVED allows >= 0)
    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Zero Active',
            '10000000-0000-0000-0000-000000000001', 0, 'piece', 'ACTIVE',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: ACTIVE item with 0 quantity was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Nonzero Depleted',
            '10000000-0000-0000-0000-000000000001', 1, 'piece', 'DEPLETED',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: DEPLETED item with positive quantity was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Bad Status',
            '10000000-0000-0000-0000-000000000001', 1, 'piece', 'CONSUMED',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: invalid status CONSUMED was allowed on inventory_items';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    -- Valid DEPLETED (qty=0) and ARCHIVED (qty=0) succeed
    INSERT INTO inventory_items (
        household_id, name, category_id, quantity, unit_code, status, created_by
    ) VALUES
        ('11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Depleted Item', '10000000-0000-0000-0000-000000000001', 0, 'piece', 'DEPLETED', 'aaaaaaaa-1111-1111-1111-111111111111'),
        ('11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Archived Item', '10000000-0000-0000-0000-000000000001', 0, 'piece', 'ARCHIVED', 'aaaaaaaa-1111-1111-1111-111111111111');

    -- 5c. package_date_type valid values including UNKNOWN, and invalid rejected
    FOREACH v_dtype IN ARRAY ARRAY['EXPIRATION', 'BEST_BEFORE', 'USE_BY', 'PRODUCTION', 'PACKED_ON', 'UNKNOWN']
    LOOP
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, package_date_type, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'Item ' || v_dtype,
            '10000000-0000-0000-0000-000000000001',
            1, 'piece', v_dtype, 'ACTIVE',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
    END LOOP;

    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, package_date_type, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Bad Date Type',
            '10000000-0000-0000-0000-000000000001', 1, 'piece', 'APPROXIMATE', 'ACTIVE',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: invalid package_date_type APPROXIMATE was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, package_date_type, status, created_by
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Null Date Type',
            '10000000-0000-0000-0000-000000000001', 1, 'piece', NULL, 'ACTIVE',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: NULL package_date_type was allowed';
    EXCEPTION WHEN not_null_violation THEN
        NULL;
    END;

    -- 5d. inventory_transactions quantity math, delta sign, and waste_reason enum
    v_item_id := '55555555-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'CONSUMED',
            1.000, 2.000, 3.000,
            'aaaaaaaa-1111-1111-1111-111111111111', 'bad-sign-consumed'
        );
        RAISE EXCEPTION 'FAIL: CONSUMED with positive delta was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'ADJUSTED',
            0.000, 2.000, 2.000,
            'aaaaaaaa-1111-1111-1111-111111111111', 'bad-zero-delta'
        );
        RAISE EXCEPTION 'FAIL: zero quantity_delta was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'CONSUMED',
            -1.000, 2.000, 1.500,
            'aaaaaaaa-1111-1111-1111-111111111111', 'bad-math'
        );
        RAISE EXCEPTION 'FAIL: inconsistent quantity equation was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'CONSUMED',
            -3.000, 2.000, -1.000,
            'aaaaaaaa-1111-1111-1111-111111111111', 'bad-negative-after'
        );
        RAISE EXCEPTION 'FAIL: negative quantity_after was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    -- Valid waste reasons
    FOREACH v_reason IN ARRAY ARRAY['EXPIRED', 'QUALITY_DETERIORATION', 'LEFTOVER', 'DAMAGED', 'OTHER', 'UNKNOWN']
    LOOP
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            reason, actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'WASTED',
            -0.100, 2.000, 1.900,
            v_reason, 'aaaaaaaa-1111-1111-1111-111111111111', 'waste-valid-' || v_reason
        );
    END LOOP;

    -- Invalid waste reason rejected
    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            reason, actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v_item_id, 'WASTED',
            -0.100, 2.000, 1.900,
            'SPOILED', 'aaaaaaaa-1111-1111-1111-111111111111', 'waste-invalid-reason'
        );
        RAISE EXCEPTION 'FAIL: invalid waste reason SPOILED was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    -- 5e. scan_jobs status constraint (requires explicit review/confirmation states)
    BEGIN
        INSERT INTO scan_jobs (
            household_id, requested_by, status
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'aaaaaaaa-1111-1111-1111-111111111111',
            'AUTO_COMMITTED'
        );
        RAISE EXCEPTION 'FAIL: invalid scan_jobs status AUTO_COMMITTED was allowed';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    RAISE NOTICE 'PASS: Check constraints verified (quantity, status, package_date_type, transaction math/sign, waste_reason, scan_jobs)';
END $$;

-- ============================================================================
-- 6. Idempotency Key Uniqueness Verification
-- ============================================================================
DO $$
BEGIN
    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            '55555555-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
            'RESTOCKED',
            1.000, 2.000, 3.000,
            'aaaaaaaa-1111-1111-1111-111111111111',
            'idem-a-1'
        );
        RAISE EXCEPTION 'FAIL: duplicate (household_id, idempotency_key) was allowed';
    EXCEPTION WHEN unique_violation THEN
        NULL;
    END;

    -- Same idempotency_key in a different household must succeed
    INSERT INTO inventory_transactions (
        household_id, inventory_item_id, transaction_type,
        quantity_delta, quantity_before, quantity_after,
        actor_user_id, idempotency_key
    ) VALUES (
        '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
        'RESTOCKED',
        1.000, 3.000, 4.000,
        'bbbbbbbb-2222-2222-2222-222222222222',
        'idem-a-1'
    );

    RAISE NOTICE 'PASS: UNIQUE (household_id, idempotency_key) verified';
END $$;

-- ============================================================================
-- 7. RLS Verification Using Non-Superuser Role (freshly_app)
-- ============================================================================
DO $$
DECLARE
    v_super      BOOLEAN;
    v_bypassrls  BOOLEAN;
    v_canlogin   BOOLEAN;
    v_rls_count  INTEGER;
BEGIN
    SELECT rolsuper, rolbypassrls, rolcanlogin
    INTO v_super, v_bypassrls, v_canlogin
    FROM pg_roles
    WHERE rolname = 'freshly_app';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'FAIL: role freshly_app does not exist';
    END IF;
    IF v_super THEN
        RAISE EXCEPTION 'FAIL: freshly_app must NOT have SUPERUSER';
    END IF;
    IF v_bypassrls THEN
        RAISE EXCEPTION 'FAIL: freshly_app must NOT have BYPASSRLS';
    END IF;
    IF NOT v_canlogin THEN
        RAISE EXCEPTION 'FAIL: freshly_app must have LOGIN';
    END IF;

    SELECT COUNT(*) INTO v_rls_count
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public'
      AND c.relkind = 'r'
      AND c.relrowsecurity = TRUE;

    IF v_rls_count <> 15 THEN
        RAISE EXCEPTION 'FAIL: expected 15 RLS-enabled tables, got %', v_rls_count;
    END IF;

    RAISE NOTICE 'PASS: freshly_app role attributes (non-superuser, no BYPASSRLS) and 15 RLS tables verified';
END $$;

SET LOCAL ROLE freshly_app;

-- 7a. Fail-closed when app.current_user_id is unset
DO $$
DECLARE
    v_cnt INTEGER;
BEGIN
    PERFORM set_config('app.current_user_id', '', true);

    SELECT COUNT(*) INTO v_cnt FROM households;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: unset current_user_id saw % households', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM inventory_items;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: unset current_user_id saw % inventory_items', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM inventory_transactions;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: unset current_user_id saw % inventory_transactions', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM notifications;
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: unset current_user_id saw % notifications', v_cnt; END IF;

    RAISE NOTICE 'PASS: RLS fails closed when app.current_user_id is unset';
END $$;

-- 7b. User A isolation: read, insert, update, delete boundaries against User B
SELECT set_config('app.current_user_id', 'aaaaaaaa-1111-1111-1111-111111111111', true) AS active_user_a;

DO $$
DECLARE
    v_cnt INTEGER;
    v_row_count INTEGER;
BEGIN
    -- Can read User A's household; cannot read User B's household
    SELECT COUNT(*) INTO v_cnt FROM households;
    IF v_cnt <> 1 THEN RAISE EXCEPTION 'FAIL: User A expected 1 household, saw %', v_cnt; END IF;

    SELECT COUNT(*) INTO v_cnt FROM households WHERE id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B'; END IF;

    -- Can read User A's storage locations, inventory items, transactions, evaluations, scan jobs/results, notifications
    SELECT COUNT(*) INTO v_cnt FROM storage_locations WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B storage_locations'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM inventory_items WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B inventory_items'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM inventory_transactions WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B inventory_transactions'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM expiry_evaluations WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B expiry_evaluations'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM scan_jobs WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B scan_jobs'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM scan_results WHERE household_id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw Household B scan_results'; END IF;

    SELECT COUNT(*) INTO v_cnt FROM notifications WHERE user_id = 'bbbbbbbb-2222-2222-2222-222222222222';
    IF v_cnt <> 0 THEN RAISE EXCEPTION 'FAIL: User A saw User B notifications'; END IF;

    -- Confirm User A DOES see their own household data
    SELECT COUNT(*) INTO v_cnt FROM inventory_items WHERE household_id = '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    IF v_cnt < 1 THEN RAISE EXCEPTION 'FAIL: User A could not read own Household A inventory_items'; END IF;

    -- Cannot INSERT into Household B
    BEGIN
        INSERT INTO storage_locations (household_id, name, storage_type)
        VALUES ('22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Intruder Shelf', 'PANTRY');
        RAISE EXCEPTION 'FAIL: User A inserted storage_location into Household B';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_items (
            household_id, name, category_id, quantity, unit_code, status, created_by
        ) VALUES (
            '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'Intruder Item',
            '10000000-0000-0000-0000-000000000001',
            1, 'piece', 'ACTIVE',
            'aaaaaaaa-1111-1111-1111-111111111111'
        );
        RAISE EXCEPTION 'FAIL: User A inserted inventory_item into Household B';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;

    BEGIN
        INSERT INTO inventory_transactions (
            household_id, inventory_item_id, transaction_type,
            quantity_delta, quantity_before, quantity_after,
            actor_user_id, idempotency_key
        ) VALUES (
            '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'RESTOCKED',
            1, 3, 4,
            'aaaaaaaa-1111-1111-1111-111111111111',
            'rls-cross-hh-tx'
        );
        RAISE EXCEPTION 'FAIL: User A inserted inventory_transaction into Household B';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;

    BEGIN
        INSERT INTO notifications (
            user_id, household_id, notification_type, title, message
        ) VALUES (
            'bbbbbbbb-2222-2222-2222-222222222222',
            '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
            'SYSTEM', 'Spoof', 'Spoofed notification'
        );
        RAISE EXCEPTION 'FAIL: User A inserted notification for User B';
    EXCEPTION WHEN insufficient_privilege THEN
        NULL;
    END;

    -- Cannot UPDATE Household B rows (0 rows affected due to RLS USING filter)
    UPDATE households
    SET name = 'Hijacked B'
    WHERE id = '22222222-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count <> 0 THEN RAISE EXCEPTION 'FAIL: User A updated % rows in Household B', v_row_count; END IF;

    UPDATE inventory_items
    SET name = 'Hijacked Milk B'
    WHERE id = '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count <> 0 THEN RAISE EXCEPTION 'FAIL: User A updated % inventory_items in Household B', v_row_count; END IF;

    -- Cannot DELETE Household B rows (0 rows affected)
    DELETE FROM inventory_items WHERE id = '55555555-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count <> 0 THEN RAISE EXCEPTION 'FAIL: User A deleted % inventory_items in Household B', v_row_count; END IF;

    -- Append-only under freshly_app: UPDATE/DELETE on User A's own inventory_transactions must affect 0 rows
    UPDATE inventory_transactions
    SET reason = 'OTHER'
    WHERE id = '66666666-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count <> 0 THEN RAISE EXCEPTION 'FAIL: User A updated % own inventory_transactions', v_row_count; END IF;

    DELETE FROM inventory_transactions
    WHERE id = '66666666-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count <> 0 THEN RAISE EXCEPTION 'FAIL: User A deleted % own inventory_transactions', v_row_count; END IF;

    -- User A CAN insert/update within their own Household A
    INSERT INTO inventory_items (
        id, household_id, name, category_id, quantity, unit_code,
        storage_location_id, package_date_type, status, created_by
    ) VALUES (
        '55555555-cccc-cccc-cccc-aaaaaaaaaaaa',
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'User A Yogurt',
        '10000000-0000-0000-0000-000000000001',
        1.000, 'pack',
        '44444444-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        'UNKNOWN', 'ACTIVE',
        'aaaaaaaa-1111-1111-1111-111111111111'
    );

    INSERT INTO inventory_transactions (
        household_id, inventory_item_id, transaction_type,
        quantity_delta, quantity_before, quantity_after,
        actor_user_id, idempotency_key
    ) VALUES (
        '11111111-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
        '55555555-cccc-cccc-cccc-aaaaaaaaaaaa',
        'INITIAL_STOCK',
        1.000, 0.000, 1.000,
        'aaaaaaaa-1111-1111-1111-111111111111',
        'rls-own-hh-tx'
    );

    RAISE NOTICE 'PASS: RLS isolation verified for User A (freshly_app role)';
END $$;

RESET ROLE;
ROLLBACK;
