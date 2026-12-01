-- 000008_create_scan_tables.up.sql
-- AI scan jobs and non-authoritative extracted candidate results.

CREATE TABLE scan_jobs (
    id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id              UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    requested_by              UUID NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    status                    TEXT NOT NULL DEFAULT 'QUEUED',
    image_object_key          TEXT,
    image_content_type        TEXT,
    image_size_bytes          BIGINT,
    confirmed_inventory_item_id UUID,
    processing_started_at     TIMESTAMPTZ,
    processing_completed_at   TIMESTAMPTZ,
    expires_at                TIMESTAMPTZ,
    error_code                TEXT,
    error_message             TEXT,
    created_at                TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT uq_scan_jobs_id_household_id UNIQUE (id, household_id),
    CONSTRAINT fk_scan_jobs_confirmed_item_household
        FOREIGN KEY (confirmed_inventory_item_id, household_id)
        REFERENCES inventory_items(id, household_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_scan_jobs_status CHECK (
        status IN (
            'QUEUED',
            'UPLOADING',
            'PROCESSING',
            'REVIEW_REQUIRED',
            'CONFIRMED',
            'REJECTED',
            'CANCELLED',
            'FAILED',
            'EXPIRED'
        )
    ),
    CONSTRAINT chk_scan_jobs_image_size_nonnegative CHECK (image_size_bytes IS NULL OR image_size_bytes >= 0)
);

CREATE INDEX idx_scan_jobs_household_id_created_at
    ON scan_jobs (household_id, created_at DESC);

CREATE INDEX idx_scan_jobs_requested_by_created_at
    ON scan_jobs (requested_by, created_at DESC);

CREATE INDEX idx_scan_jobs_status_created_at
    ON scan_jobs (status, created_at);

CREATE TRIGGER trg_scan_jobs_set_updated_at
    BEFORE UPDATE ON scan_jobs
    FOR EACH ROW
    EXECUTE FUNCTION set_updated_at();

CREATE TABLE scan_results (
    id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id           UUID NOT NULL REFERENCES households(id) ON DELETE RESTRICT,
    scan_job_id            UUID NOT NULL,
    candidate_name         TEXT,
    candidate_category     TEXT,
    candidate_brand        TEXT,
    candidate_quantity     NUMERIC(12,3),
    candidate_unit         TEXT,
    candidate_package_date DATE,
    candidate_date_type    TEXT NOT NULL DEFAULT 'UNKNOWN',
    confidence             NUMERIC(5,4),
    extracted_text         TEXT,
    uncertain_fields       JSONB NOT NULL DEFAULT '[]'::jsonb,
    processing_metadata    JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at             TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT fk_scan_results_job_household
        FOREIGN KEY (scan_job_id, household_id)
        REFERENCES scan_jobs(id, household_id)
        ON DELETE CASCADE,
    CONSTRAINT chk_scan_results_candidate_quantity CHECK (candidate_quantity IS NULL OR candidate_quantity > 0),
    CONSTRAINT chk_scan_results_candidate_date_type CHECK (
        candidate_date_type IN ('EXPIRATION', 'BEST_BEFORE', 'USE_BY', 'PRODUCTION', 'PACKED_ON', 'UNKNOWN')
    ),
    CONSTRAINT chk_scan_results_confidence CHECK (confidence IS NULL OR (confidence >= 0 AND confidence <= 1)),
    CONSTRAINT chk_scan_results_uncertain_fields_array CHECK (jsonb_typeof(uncertain_fields) = 'array'),
    CONSTRAINT chk_scan_results_processing_metadata_object CHECK (jsonb_typeof(processing_metadata) = 'object')
);

CREATE INDEX idx_scan_results_scan_job_id
    ON scan_results (scan_job_id);
