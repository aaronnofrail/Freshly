DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'freshly_app') THEN
        CREATE ROLE freshly_app LOGIN PASSWORD 'freshly_app';
    END IF;
END
$$;

GRANT CONNECT ON DATABASE freshly_dev TO freshly_app;
