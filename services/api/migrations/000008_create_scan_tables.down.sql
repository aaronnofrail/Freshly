-- 000008_create_scan_tables.down.sql
-- Reverse scan results and scan jobs.

DROP TABLE IF EXISTS scan_results;

DROP TRIGGER IF EXISTS trg_scan_jobs_set_updated_at ON scan_jobs;
DROP TABLE IF EXISTS scan_jobs;
