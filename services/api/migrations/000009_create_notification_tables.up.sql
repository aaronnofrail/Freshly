-- 000009_create_notification_tables.up.sql
-- User notifications, notification preferences, and push device tokens.

CREATE TABLE notifications (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    household_id      UUID REFERENCES households(id) ON DELETE CASCADE,
    notification_type TEXT NOT NULL,
    title             TEXT NOT NULL,
    message           TEXT NOT NULL,
    reference_type    TEXT,
    reference_id      UUID,
    read_at           TIMESTAMPTZ,
    deduplication_key TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_notifications_type CHECK (
        notification_type IN (
            'INVENTORY_ATTENTION',
            'EXPIRY_PRIORITY_CHANGED',
            'HOUSEHOLD_INVITATION',
            'SCAN_COMPLETED',
            'HOUSEHOLD_ACTIVITY',
            'ACCOUNT',
            'SYSTEM'
        )
    ),
    CONSTRAINT chk_notifications_title_nonempty CHECK (LENGTH(TRIM(title)) > 0),
    CONSTRAINT chk_notifications_message_nonempty CHECK (LENGTH(TRIM(message)) > 0)
);

CREATE INDEX idx_notifications_user_id_created_at
    ON notifications (user_id, created_at DESC);

CREATE INDEX idx_notifications_user_id_read_at_created_at
    ON notifications (user_id, read_at, created_at DESC);

CREATE INDEX idx_notifications_household_id_created_at
    ON notifications (household_id, created_at DESC);

CREATE UNIQUE INDEX idx_notifications_user_id_deduplication_key
    ON notifications (user_id, deduplication_key)
    WHERE deduplication_key IS NOT NULL;

CREATE TABLE notification_preferences (
    id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id            UUID NOT NULL CONSTRAINT uq_notification_preferences_user_id UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    push_enabled       BOOLEAN NOT NULL DEFAULT TRUE,
    in_app_enabled     BOOLEAN NOT NULL DEFAULT TRUE,
    categories         JSONB NOT NULL DEFAULT '{}'::jsonb,
    reminder_lead_days INTEGER NOT NULL DEFAULT 3,
    quiet_hours_start  TIME,
    quiet_hours_end    TIME,
    created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_notification_preferences_categories_object CHECK (jsonb_typeof(categories) = 'object'),
    CONSTRAINT chk_notification_preferences_reminder_lead_days CHECK (
        reminder_lead_days >= 0 AND reminder_lead_days <= 30
    )
);

CREATE TRIGGER trg_notification_preferences_set_updated_at
    BEFORE UPDATE ON notification_preferences
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE device_tokens (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    platform          TEXT NOT NULL,
    token             TEXT NOT NULL,
    device_identifier TEXT,
    last_seen_at      TIMESTAMPTZ,
    revoked_at        TIMESTAMPTZ,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT uq_device_tokens_user_id_token UNIQUE (user_id, token),
    CONSTRAINT chk_device_tokens_platform CHECK (platform IN ('ANDROID', 'IOS', 'WEB')),
    CONSTRAINT chk_device_tokens_token_nonempty CHECK (LENGTH(TRIM(token)) > 0)
);

CREATE INDEX idx_device_tokens_user_id_revoked_at
    ON device_tokens (user_id, revoked_at);

CREATE TRIGGER trg_device_tokens_set_updated_at
    BEFORE UPDATE ON device_tokens
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
