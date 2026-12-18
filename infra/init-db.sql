-- Inicialización de roles y base de datos aislada para Identity Service (desarrollo local).
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'identity_migrator') THEN
        CREATE ROLE identity_migrator LOGIN PASSWORD 'identity_migrator_dev_only';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'identity_app') THEN
        CREATE ROLE identity_app LOGIN PASSWORD 'identity_app_dev_only';
    END IF;
END
$$;

SELECT 'CREATE DATABASE db_identity OWNER identity_migrator ENCODING ''UTF8'''
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'db_identity')\gexec

REVOKE CONNECT ON DATABASE db_identity FROM PUBLIC;
GRANT CONNECT ON DATABASE db_identity TO identity_migrator, identity_app;
