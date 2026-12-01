-- 000004_create_household_tables.down.sql
-- Reverse household tables.

DROP TRIGGER IF EXISTS trg_household_invitations_set_updated_at ON household_invitations;
DROP TABLE IF EXISTS household_invitations;

DROP TRIGGER IF EXISTS trg_household_members_set_updated_at ON household_members;
DROP TABLE IF EXISTS household_members;

DROP TRIGGER IF EXISTS trg_households_set_updated_at ON households;
DROP TABLE IF EXISTS households;
