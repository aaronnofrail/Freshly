-- 000011_create_sync_tables.up.sql
-- Offline synchronization devices and idempotent operation queue.

CREATE TABLE sync_devices (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    device_identifier TEXT NOT NULL,
    platform          TEXT NOT NULL,
    last_synced_at    TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    revoked_at        TIMESTAMPTZ,

    CONSTRAINT uq_sync_devices_user_id_device_identifier UNIQUE (user_id, device_identifier),
    CONSTRAINT chk_sync_devices_device_identifier_nonempty CHECK (LENGTH(TRIM(device_identifier)) > 0),
    CONSTRAINT chk_sync_devices_platform CHECK (platform IN ('ANDROID', 'IOS', 'WEB'))
);

CREATE INDEX idx_sync_devices_user_id_revoked_at
    ON sync_devices (user_id, revoked_at);

CREATE TRIGGER trg_sync_devices_set_updated_at
    BEFORE UPDATE ON sync_devices
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE sync_operations (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    device_id       UUID NOT NULL REFERENCES sync_devices(id) ON DELETE RESTRICT,
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    household_id    UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    operation_type  TEXT NOT NULL,
    entity_type     TEXT NOT NULL,
    entity_id       UUID,
    payload         JSONB NOT NULL DEFAULT '{}'::jsonb,
    idempotency_key TEXT NOT NULL,
    base_version    INTEGER,
    status          TEXT NOT NULL DEFAULT 'PENDING',
    server_result   JSONB,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    processed_at    TIMESTAMPTZ,

    CONSTRAINT uq_sync_operations_device_id_idempotency_key UNIQUE (device_id, idempotency_key),
    CONSTRAINT chk_sync_operations_operation_type_nonempty CHECK (LENGTH(TRIM(operation_type)) > 0),
    CONSTRAINT chk_sync_operations_entity_type_nonempty CHECK (LENGTH(TRIM(entity_type)) > 0),
    CONSTRAINT chk_sync_operations_idempotency_key_nonempty CHECK (LENGTH(TRIM(idempotency_key)) > 0),
    CONSTRAINT chk_sync_operations_payload_object CHECK (jsonb_typeof(payload) = 'object'),
    CONSTRAINT chk_sync_operations_base_version CHECK (base_version IS NULL OR base_version >= 1),
    CONSTRAINT chk_sync_operations_status CHECK (status IN ('PENDING', 'SYNCING', 'SYNCED', 'CONFLICT', 'FAILED')),
    CONSTRAINT chk_sync_operations_server_result_object CHECK (
        server_result IS NULL OR jsonb_typeof(server_result) = 'object'
    )
);

CREATE INDEX idx_sync_operations_user_id_status_created_at
    ON sync_operations (user_id, status, created_at);

CREATE INDEX idx_sync_operations_household_id_status_created_at
    ON sync_operations (household_id, status, created_at);
