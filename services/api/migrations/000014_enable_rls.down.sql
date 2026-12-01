-- 000014_enable_rls.down.sql
-- Disable Row-Level Security policies and drop RLS helper functions.

DROP POLICY IF EXISTS rls_sync_devices_user_all ON sync_devices;
ALTER TABLE sync_devices DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_device_tokens_user_all ON device_tokens;
ALTER TABLE device_tokens DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_notification_preferences_user_all ON notification_preferences;
ALTER TABLE notification_preferences DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_notifications_user_all ON notifications;
ALTER TABLE notifications DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_sync_operations_user_member_all ON sync_operations;
ALTER TABLE sync_operations DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_activity_logs_insert ON activity_logs;
DROP POLICY IF EXISTS rls_activity_logs_select ON activity_logs;
ALTER TABLE activity_logs DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_scan_results_member_all ON scan_results;
ALTER TABLE scan_results DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_scan_jobs_member_all ON scan_jobs;
ALTER TABLE scan_jobs DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_expiry_evaluations_insert ON expiry_evaluations;
DROP POLICY IF EXISTS rls_expiry_evaluations_select ON expiry_evaluations;
ALTER TABLE expiry_evaluations DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_inventory_transactions_insert ON inventory_transactions;
DROP POLICY IF EXISTS rls_inventory_transactions_select ON inventory_transactions;
ALTER TABLE inventory_transactions DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_inventory_items_member_all ON inventory_items;
ALTER TABLE inventory_items DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_storage_locations_member_all ON storage_locations;
ALTER TABLE storage_locations DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_household_invitations_delete ON household_invitations;
DROP POLICY IF EXISTS rls_household_invitations_update ON household_invitations;
DROP POLICY IF EXISTS rls_household_invitations_insert ON household_invitations;
DROP POLICY IF EXISTS rls_household_invitations_select ON household_invitations;
ALTER TABLE household_invitations DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_household_members_delete ON household_members;
DROP POLICY IF EXISTS rls_household_members_update ON household_members;
DROP POLICY IF EXISTS rls_household_members_insert ON household_members;
DROP POLICY IF EXISTS rls_household_members_select ON household_members;
ALTER TABLE household_members DISABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS rls_households_delete ON households;
DROP POLICY IF EXISTS rls_households_update ON households;
DROP POLICY IF EXISTS rls_households_insert ON households;
DROP POLICY IF EXISTS rls_households_select ON households;
ALTER TABLE households DISABLE ROW LEVEL SECURITY;

DROP FUNCTION IF EXISTS app_is_household_owner(UUID);
DROP FUNCTION IF EXISTS app_is_household_member(UUID);
DROP FUNCTION IF EXISTS app_current_user_id();
