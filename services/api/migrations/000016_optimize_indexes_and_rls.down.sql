-- 000016_optimize_indexes_and_rls.down.sql
-- Revert optimization indexes and restore original RLS policies/functions from 000014.

DROP POLICY IF EXISTS rls_sync_devices_user_all ON sync_devices;
CREATE POLICY rls_sync_devices_user_all ON sync_devices
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

DROP POLICY IF EXISTS rls_device_tokens_user_all ON device_tokens;
CREATE POLICY rls_device_tokens_user_all ON device_tokens
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

DROP POLICY IF EXISTS rls_notification_preferences_user_all ON notification_preferences;
CREATE POLICY rls_notification_preferences_user_all ON notification_preferences
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

DROP POLICY IF EXISTS rls_notifications_user_all ON notifications;
CREATE POLICY rls_notifications_user_all ON notifications
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

DROP POLICY IF EXISTS rls_sync_operations_user_member_all ON sync_operations;
CREATE POLICY rls_sync_operations_user_member_all ON sync_operations
    FOR ALL
    USING (user_id = app_current_user_id() AND app_is_household_member(household_id))
    WITH CHECK (user_id = app_current_user_id() AND app_is_household_member(household_id));

DROP POLICY IF EXISTS rls_household_invitations_update ON household_invitations;
CREATE POLICY rls_household_invitations_update ON household_invitations
    FOR UPDATE
    USING (
        app_is_household_owner(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = app_current_user_id())
    )
    WITH CHECK (
        app_is_household_owner(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = app_current_user_id())
    );

DROP POLICY IF EXISTS rls_household_invitations_insert ON household_invitations;
CREATE POLICY rls_household_invitations_insert ON household_invitations
    FOR INSERT
    WITH CHECK (app_is_household_owner(household_id) AND invited_by = app_current_user_id());

DROP POLICY IF EXISTS rls_household_invitations_select ON household_invitations;
CREATE POLICY rls_household_invitations_select ON household_invitations
    FOR SELECT
    USING (
        app_is_household_member(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = app_current_user_id())
    );

DROP POLICY IF EXISTS rls_household_members_update ON household_members;
CREATE POLICY rls_household_members_update ON household_members
    FOR UPDATE
    USING (app_is_household_owner(household_id) OR user_id = app_current_user_id())
    WITH CHECK (
        app_is_household_owner(household_id)
        OR (
            user_id = app_current_user_id()
            AND (
                status IN ('LEFT', 'INVITED')
                OR EXISTS (
                    SELECT 1
                    FROM household_invitations hi
                    JOIN users u ON u.id = app_current_user_id()
                    WHERE hi.household_id = household_members.household_id
                      AND hi.invited_email = u.email
                      AND hi.status IN ('PENDING', 'ACCEPTED')
                )
            )
        )
    );

DROP POLICY IF EXISTS rls_household_members_insert ON household_members;
CREATE POLICY rls_household_members_insert ON household_members
    FOR INSERT
    WITH CHECK (
        app_is_household_owner(household_id)
        OR (
            user_id = app_current_user_id()
            AND EXISTS (
                SELECT 1
                FROM households h
                WHERE h.id = household_members.household_id
                  AND h.created_by = app_current_user_id()
            )
        )
        OR (
            user_id = app_current_user_id()
            AND EXISTS (
                SELECT 1
                FROM household_invitations hi
                JOIN users u ON u.id = app_current_user_id()
                WHERE hi.household_id = household_members.household_id
                  AND hi.invited_email = u.email
                  AND hi.status IN ('PENDING', 'ACCEPTED')
            )
        )
    );

DROP POLICY IF EXISTS rls_household_members_select ON household_members;
CREATE POLICY rls_household_members_select ON household_members
    FOR SELECT
    USING (user_id = app_current_user_id() OR app_is_household_member(household_id));

DROP POLICY IF EXISTS rls_households_insert ON households;
CREATE POLICY rls_households_insert ON households
    FOR INSERT
    WITH CHECK (created_by = app_current_user_id());

DROP POLICY IF EXISTS rls_households_select ON households;
CREATE POLICY rls_households_select ON households
    FOR SELECT
    USING (created_by = app_current_user_id() OR app_is_household_member(id));

CREATE OR REPLACE FUNCTION app_is_household_owner(target_household_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM household_members hm
        WHERE hm.household_id = target_household_id
          AND hm.user_id = app_current_user_id()
          AND hm.role = 'OWNER'
          AND hm.status = 'ACTIVE'
    );
$$;

CREATE OR REPLACE FUNCTION app_is_household_member(target_household_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM household_members hm
        WHERE hm.household_id = target_household_id
          AND hm.user_id = app_current_user_id()
          AND hm.status = 'ACTIVE'
    );
$$;

DROP INDEX IF EXISTS idx_scan_results_household_id;
DROP INDEX IF EXISTS idx_scan_jobs_confirmed_inventory_item;
DROP INDEX IF EXISTS idx_expiry_evaluations_shelf_life_rule_id;
DROP INDEX IF EXISTS idx_inventory_transactions_household_actor_created;
DROP INDEX IF EXISTS idx_inventory_transactions_actor_user_id;
DROP INDEX IF EXISTS idx_inventory_items_created_by;
DROP INDEX IF EXISTS idx_household_invitations_accepted_by;
DROP INDEX IF EXISTS idx_household_invitations_invited_by;
DROP INDEX IF EXISTS idx_households_created_by;

DROP INDEX IF EXISTS idx_sync_operations_pending_household;
DROP INDEX IF EXISTS idx_background_jobs_pending_available;
DROP INDEX IF EXISTS idx_outbox_events_pending_available;
DROP INDEX IF EXISTS idx_shelf_life_rules_verified_active_subtype;
DROP INDEX IF EXISTS idx_shelf_life_rules_verified_active_category;
DROP INDEX IF EXISTS idx_shelf_life_rules_verified_active_product;
DROP INDEX IF EXISTS idx_password_reset_tokens_unused;
DROP INDEX IF EXISTS idx_email_verification_tokens_unused;
DROP INDEX IF EXISTS idx_user_sessions_active_user_expires;
DROP INDEX IF EXISTS idx_notifications_unread_user_created;
DROP INDEX IF EXISTS idx_inventory_items_active_household_category;
DROP INDEX IF EXISTS idx_inventory_items_active_household_updated;
DROP INDEX IF EXISTS idx_household_members_active_household_user;
DROP INDEX IF EXISTS idx_household_members_active_user_household;

DROP INDEX IF EXISTS idx_expiry_evaluations_household_item_latest;
DROP INDEX IF EXISTS idx_expiry_evaluations_item_latest_cover;

DROP INDEX IF EXISTS idx_food_categories_slug_trgm;
DROP INDEX IF EXISTS idx_food_categories_name_trgm;
DROP INDEX IF EXISTS idx_food_products_brand_trgm;
DROP INDEX IF EXISTS idx_food_products_name_trgm;
DROP INDEX IF EXISTS idx_inventory_items_notes_trgm;
DROP INDEX IF EXISTS idx_inventory_items_name_trgm;

DROP EXTENSION IF EXISTS pg_trgm;
