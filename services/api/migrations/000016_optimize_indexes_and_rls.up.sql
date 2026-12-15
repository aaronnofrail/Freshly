-- 000016_optimize_indexes_and_rls.up.sql
-- Apply Supabase Postgres best practices: trigram search indexes, partial/covering indexes,
-- missing foreign key indexes, and InitPlan-cached RLS policy predicates.

-- 1. Enable pg_trgm for fast ILIKE '%...%' substring search
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- 2. Trigram GIN indexes for ILIKE search endpoints (inventory + catalog)
CREATE INDEX IF NOT EXISTS idx_inventory_items_name_trgm
    ON inventory_items USING gin (name gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_inventory_items_notes_trgm
    ON inventory_items USING gin (notes gin_trgm_ops)
    WHERE notes IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_food_products_name_trgm
    ON food_products USING gin (name gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_food_products_brand_trgm
    ON food_products USING gin (brand gin_trgm_ops)
    WHERE brand IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_food_categories_name_trgm
    ON food_categories USING gin (name gin_trgm_ops);

CREATE INDEX IF NOT EXISTS idx_food_categories_slug_trgm
    ON food_categories USING gin (slug gin_trgm_ops);

-- 3. Covering & composite indexes for latest-evaluation LATERAL lookups
CREATE INDEX IF NOT EXISTS idx_expiry_evaluations_item_latest_cover
    ON expiry_evaluations (inventory_item_id, evaluated_at DESC, created_at DESC)
    INCLUDE (priority);

CREATE INDEX IF NOT EXISTS idx_expiry_evaluations_household_item_latest
    ON expiry_evaluations (household_id, inventory_item_id, evaluated_at DESC, created_at DESC);

-- 4. Partial & covering indexes for hot filtered queries
CREATE INDEX IF NOT EXISTS idx_household_members_active_user_household
    ON household_members (user_id, household_id)
    INCLUDE (role)
    WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_household_members_active_household_user
    ON household_members (household_id, user_id)
    INCLUDE (role)
    WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_inventory_items_active_household_updated
    ON inventory_items (household_id, updated_at DESC)
    WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_inventory_items_active_household_category
    ON inventory_items (household_id, category_id)
    WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS idx_notifications_unread_user_created
    ON notifications (user_id, created_at DESC)
    WHERE read_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_user_sessions_active_user_expires
    ON user_sessions (user_id, expires_at)
    WHERE revoked_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_email_verification_tokens_unused
    ON email_verification_tokens (user_id, expires_at)
    WHERE used_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_password_reset_tokens_unused
    ON password_reset_tokens (user_id, expires_at)
    WHERE used_at IS NULL;

CREATE INDEX IF NOT EXISTS idx_shelf_life_rules_verified_active_product
    ON shelf_life_rules (food_product_id, effective_from DESC, version DESC)
    WHERE is_active = TRUE AND evidence_status = 'VERIFIED';

CREATE INDEX IF NOT EXISTS idx_shelf_life_rules_verified_active_category
    ON shelf_life_rules (category_id, effective_from DESC, version DESC)
    WHERE is_active = TRUE AND evidence_status = 'VERIFIED';

CREATE INDEX IF NOT EXISTS idx_shelf_life_rules_verified_active_subtype
    ON shelf_life_rules (effective_from DESC, version DESC)
    WHERE is_active = TRUE AND evidence_status = 'VERIFIED' AND food_subtype IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_outbox_events_pending_available
    ON outbox_events (available_at)
    WHERE status IN ('PENDING', 'FAILED');

CREATE INDEX IF NOT EXISTS idx_background_jobs_pending_available
    ON background_jobs (available_at)
    WHERE status IN ('PENDING', 'FAILED');

CREATE INDEX IF NOT EXISTS idx_sync_operations_pending_household
    ON sync_operations (household_id, created_at)
    WHERE status = 'PENDING';

-- 5. Missing foreign key & history filter indexes
CREATE INDEX IF NOT EXISTS idx_households_created_by
    ON households (created_by);

CREATE INDEX IF NOT EXISTS idx_household_invitations_invited_by
    ON household_invitations (invited_by);

CREATE INDEX IF NOT EXISTS idx_household_invitations_accepted_by
    ON household_invitations (accepted_by)
    WHERE accepted_by IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_inventory_items_created_by
    ON inventory_items (created_by);

CREATE INDEX IF NOT EXISTS idx_inventory_transactions_actor_user_id
    ON inventory_transactions (actor_user_id);

CREATE INDEX IF NOT EXISTS idx_inventory_transactions_household_actor_created
    ON inventory_transactions (household_id, actor_user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_expiry_evaluations_shelf_life_rule_id
    ON expiry_evaluations (shelf_life_rule_id)
    WHERE shelf_life_rule_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_scan_jobs_confirmed_inventory_item
    ON scan_jobs (confirmed_inventory_item_id, household_id)
    WHERE confirmed_inventory_item_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_scan_results_household_id
    ON scan_results (household_id);

-- 6. Optimize RLS helper functions and policies for statement-level InitPlan caching
CREATE OR REPLACE FUNCTION app_is_household_member(target_household_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM household_members hm
        WHERE hm.household_id = target_household_id
          AND hm.user_id = (SELECT app_current_user_id())
          AND hm.status = 'ACTIVE'
    );
$$;

CREATE OR REPLACE FUNCTION app_is_household_owner(target_household_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM household_members hm
        WHERE hm.household_id = target_household_id
          AND hm.user_id = (SELECT app_current_user_id())
          AND hm.role = 'OWNER'
          AND hm.status = 'ACTIVE'
    );
$$;

DROP POLICY IF EXISTS rls_households_select ON households;
CREATE POLICY rls_households_select ON households
    FOR SELECT
    USING (created_by = (SELECT app_current_user_id()) OR app_is_household_member(id));

DROP POLICY IF EXISTS rls_households_insert ON households;
CREATE POLICY rls_households_insert ON households
    FOR INSERT
    WITH CHECK (created_by = (SELECT app_current_user_id()));

DROP POLICY IF EXISTS rls_household_members_select ON household_members;
CREATE POLICY rls_household_members_select ON household_members
    FOR SELECT
    USING (user_id = (SELECT app_current_user_id()) OR app_is_household_member(household_id));

DROP POLICY IF EXISTS rls_household_members_insert ON household_members;
CREATE POLICY rls_household_members_insert ON household_members
    FOR INSERT
    WITH CHECK (
        app_is_household_owner(household_id)
        OR (
            user_id = (SELECT app_current_user_id())
            AND EXISTS (
                SELECT 1
                FROM households h
                WHERE h.id = household_members.household_id
                  AND h.created_by = (SELECT app_current_user_id())
            )
        )
        OR (
            user_id = (SELECT app_current_user_id())
            AND EXISTS (
                SELECT 1
                FROM household_invitations hi
                JOIN users u ON u.id = (SELECT app_current_user_id())
                WHERE hi.household_id = household_members.household_id
                  AND hi.invited_email = u.email
                  AND hi.status IN ('PENDING', 'ACCEPTED')
            )
        )
    );

DROP POLICY IF EXISTS rls_household_members_update ON household_members;
CREATE POLICY rls_household_members_update ON household_members
    FOR UPDATE
    USING (app_is_household_owner(household_id) OR user_id = (SELECT app_current_user_id()))
    WITH CHECK (
        app_is_household_owner(household_id)
        OR (
            user_id = (SELECT app_current_user_id())
            AND (
                status IN ('LEFT', 'INVITED')
                OR EXISTS (
                    SELECT 1
                    FROM household_invitations hi
                    JOIN users u ON u.id = (SELECT app_current_user_id())
                    WHERE hi.household_id = household_members.household_id
                      AND hi.invited_email = u.email
                      AND hi.status IN ('PENDING', 'ACCEPTED')
                )
            )
        )
    );

DROP POLICY IF EXISTS rls_household_invitations_select ON household_invitations;
CREATE POLICY rls_household_invitations_select ON household_invitations
    FOR SELECT
    USING (
        app_is_household_member(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = (SELECT app_current_user_id()))
    );

DROP POLICY IF EXISTS rls_household_invitations_insert ON household_invitations;
CREATE POLICY rls_household_invitations_insert ON household_invitations
    FOR INSERT
    WITH CHECK (app_is_household_owner(household_id) AND invited_by = (SELECT app_current_user_id()));

DROP POLICY IF EXISTS rls_household_invitations_update ON household_invitations;
CREATE POLICY rls_household_invitations_update ON household_invitations
    FOR UPDATE
    USING (
        app_is_household_owner(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = (SELECT app_current_user_id()))
    )
    WITH CHECK (
        app_is_household_owner(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = (SELECT app_current_user_id()))
    );

DROP POLICY IF EXISTS rls_sync_operations_user_member_all ON sync_operations;
CREATE POLICY rls_sync_operations_user_member_all ON sync_operations
    FOR ALL
    USING (user_id = (SELECT app_current_user_id()) AND app_is_household_member(household_id))
    WITH CHECK (user_id = (SELECT app_current_user_id()) AND app_is_household_member(household_id));

DROP POLICY IF EXISTS rls_notifications_user_all ON notifications;
CREATE POLICY rls_notifications_user_all ON notifications
    FOR ALL
    USING (user_id = (SELECT app_current_user_id()))
    WITH CHECK (user_id = (SELECT app_current_user_id()));

DROP POLICY IF EXISTS rls_notification_preferences_user_all ON notification_preferences;
CREATE POLICY rls_notification_preferences_user_all ON notification_preferences
    FOR ALL
    USING (user_id = (SELECT app_current_user_id()))
    WITH CHECK (user_id = (SELECT app_current_user_id()));

DROP POLICY IF EXISTS rls_device_tokens_user_all ON device_tokens;
CREATE POLICY rls_device_tokens_user_all ON device_tokens
    FOR ALL
    USING (user_id = (SELECT app_current_user_id()))
    WITH CHECK (user_id = (SELECT app_current_user_id()));

DROP POLICY IF EXISTS rls_sync_devices_user_all ON sync_devices;
CREATE POLICY rls_sync_devices_user_all ON sync_devices
    FOR ALL
    USING (user_id = (SELECT app_current_user_id()))
    WITH CHECK (user_id = (SELECT app_current_user_id()));
