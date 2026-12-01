-- 000010_create_activity_tables.up.sql
-- Household activity log history.

CREATE TABLE activity_logs (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id  UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    actor_user_id UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    activity_type TEXT NOT NULL,
    entity_type   TEXT NOT NULL,
    entity_id     UUID NOT NULL,
    metadata      JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_activity_logs_activity_type_nonempty CHECK (LENGTH(TRIM(activity_type)) > 0),
    CONSTRAINT chk_activity_logs_entity_type_nonempty CHECK (LENGTH(TRIM(entity_type)) > 0),
    CONSTRAINT chk_activity_logs_metadata_object CHECK (jsonb_typeof(metadata) = 'object')
);

CREATE INDEX idx_activity_logs_household_id_created_at
    ON activity_logs (household_id, created_at DESC);

CREATE INDEX idx_activity_logs_actor_user_id_created_at
    ON activity_logs (actor_user_id, created_at DESC);

CREATE INDEX idx_activity_logs_entity_type_entity_id_created_at
    ON activity_logs (entity_type, entity_id, created_at DESC);
