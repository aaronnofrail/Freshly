-- 000012_create_background_tables.up.sql
-- Outbox events and PostgreSQL-backed background job queue.

CREATE TABLE outbox_events (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    aggregate_type TEXT NOT NULL,
    aggregate_id   UUID NOT NULL,
    event_type     TEXT NOT NULL,
    payload        JSONB NOT NULL DEFAULT '{}'::jsonb,
    status         TEXT NOT NULL DEFAULT 'PENDING',
    attempts       INTEGER NOT NULL DEFAULT 0,
    available_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    published_at   TIMESTAMPTZ,
    last_error     TEXT,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_outbox_events_aggregate_type_nonempty CHECK (LENGTH(TRIM(aggregate_type)) > 0),
    CONSTRAINT chk_outbox_events_event_type_nonempty CHECK (LENGTH(TRIM(event_type)) > 0),
    CONSTRAINT chk_outbox_events_payload_object CHECK (jsonb_typeof(payload) = 'object'),
    CONSTRAINT chk_outbox_events_status CHECK (status IN ('PENDING', 'PROCESSING', 'PUBLISHED', 'FAILED', 'DEAD_LETTER')),
    CONSTRAINT chk_outbox_events_attempts_nonnegative CHECK (attempts >= 0)
);

CREATE INDEX idx_outbox_events_status_available_at
    ON outbox_events (status, available_at);

CREATE INDEX idx_outbox_events_aggregate_type_aggregate_id
    ON outbox_events (aggregate_type, aggregate_id);

CREATE TRIGGER trg_outbox_events_set_updated_at
    BEFORE UPDATE ON outbox_events
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE background_jobs (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    job_type     TEXT NOT NULL,
    payload      JSONB NOT NULL DEFAULT '{}'::jsonb,
    status       TEXT NOT NULL DEFAULT 'PENDING',
    attempts     INTEGER NOT NULL DEFAULT 0,
    max_attempts INTEGER NOT NULL DEFAULT 5,
    available_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    started_at   TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    last_error   TEXT,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT chk_background_jobs_job_type_nonempty CHECK (LENGTH(TRIM(job_type)) > 0),
    CONSTRAINT chk_background_jobs_payload_object CHECK (jsonb_typeof(payload) = 'object'),
    CONSTRAINT chk_background_jobs_status CHECK (status IN ('PENDING', 'RUNNING', 'COMPLETED', 'FAILED', 'CANCELLED')),
    CONSTRAINT chk_background_jobs_attempts_nonnegative CHECK (attempts >= 0),
    CONSTRAINT chk_background_jobs_max_attempts_positive CHECK (max_attempts >= 1)
);

CREATE INDEX idx_background_jobs_status_available_at
    ON background_jobs (status, available_at);

CREATE INDEX idx_background_jobs_job_type_status
    ON background_jobs (job_type, status);

CREATE TRIGGER trg_background_jobs_set_updated_at
    BEFORE UPDATE ON background_jobs
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();
