-- 000014_enable_rls.up.sql
-- Enable Row-Level Security (RLS) defense-in-depth on household-scoped and user-scoped tables.

CREATE OR REPLACE FUNCTION app_current_user_id()
RETURNS UUID
LANGUAGE sql
STABLE
AS $$
    SELECT NULLIF(current_setting('app.current_user_id', true), '')::uuid;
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

-- 1. households
ALTER TABLE households ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_households_select ON households
    FOR SELECT
    USING (created_by = app_current_user_id() OR app_is_household_member(id));

CREATE POLICY rls_households_insert ON households
    FOR INSERT
    WITH CHECK (created_by = app_current_user_id());

CREATE POLICY rls_households_update ON households
    FOR UPDATE
    USING (app_is_household_owner(id))
    WITH CHECK (app_is_household_owner(id));

CREATE POLICY rls_households_delete ON households
    FOR DELETE
    USING (app_is_household_owner(id));

-- 2. household_members
ALTER TABLE household_members ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_household_members_select ON household_members
    FOR SELECT
    USING (user_id = app_current_user_id() OR app_is_household_member(household_id));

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

CREATE POLICY rls_household_members_delete ON household_members
    FOR DELETE
    USING (app_is_household_owner(household_id));

-- 3. household_invitations
ALTER TABLE household_invitations ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_household_invitations_select ON household_invitations
    FOR SELECT
    USING (
        app_is_household_member(household_id)
        OR invited_email = (SELECT u.email FROM users u WHERE u.id = app_current_user_id())
    );

CREATE POLICY rls_household_invitations_insert ON household_invitations
    FOR INSERT
    WITH CHECK (app_is_household_owner(household_id) AND invited_by = app_current_user_id());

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

CREATE POLICY rls_household_invitations_delete ON household_invitations
    FOR DELETE
    USING (app_is_household_owner(household_id));

-- 4. storage_locations
ALTER TABLE storage_locations ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_storage_locations_member_all ON storage_locations
    FOR ALL
    USING (app_is_household_member(household_id))
    WITH CHECK (app_is_household_member(household_id));

-- 5. inventory_items
ALTER TABLE inventory_items ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_inventory_items_member_all ON inventory_items
    FOR ALL
    USING (app_is_household_member(household_id))
    WITH CHECK (app_is_household_member(household_id));

-- 6. inventory_transactions (append-only)
ALTER TABLE inventory_transactions ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_inventory_transactions_select ON inventory_transactions
    FOR SELECT
    USING (app_is_household_member(household_id));

CREATE POLICY rls_inventory_transactions_insert ON inventory_transactions
    FOR INSERT
    WITH CHECK (app_is_household_member(household_id));

-- 7. expiry_evaluations (append-only)
ALTER TABLE expiry_evaluations ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_expiry_evaluations_select ON expiry_evaluations
    FOR SELECT
    USING (app_is_household_member(household_id));

CREATE POLICY rls_expiry_evaluations_insert ON expiry_evaluations
    FOR INSERT
    WITH CHECK (app_is_household_member(household_id));

-- 8. scan_jobs
ALTER TABLE scan_jobs ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_scan_jobs_member_all ON scan_jobs
    FOR ALL
    USING (app_is_household_member(household_id))
    WITH CHECK (app_is_household_member(household_id));

-- 9. scan_results
ALTER TABLE scan_results ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_scan_results_member_all ON scan_results
    FOR ALL
    USING (app_is_household_member(household_id))
    WITH CHECK (app_is_household_member(household_id));

-- 10. activity_logs
ALTER TABLE activity_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_activity_logs_select ON activity_logs
    FOR SELECT
    USING (app_is_household_member(household_id));

CREATE POLICY rls_activity_logs_insert ON activity_logs
    FOR INSERT
    WITH CHECK (app_is_household_member(household_id));

-- 11. sync_operations
ALTER TABLE sync_operations ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_sync_operations_user_member_all ON sync_operations
    FOR ALL
    USING (user_id = app_current_user_id() AND app_is_household_member(household_id))
    WITH CHECK (user_id = app_current_user_id() AND app_is_household_member(household_id));

-- 12. notifications (user-scoped)
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_notifications_user_all ON notifications
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

-- 13. notification_preferences (user-scoped)
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_notification_preferences_user_all ON notification_preferences
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

-- 14. device_tokens (user-scoped)
ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_device_tokens_user_all ON device_tokens
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());

-- 15. sync_devices (user-scoped)
ALTER TABLE sync_devices ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_sync_devices_user_all ON sync_devices
    FOR ALL
    USING (user_id = app_current_user_id())
    WITH CHECK (user_id = app_current_user_id());
