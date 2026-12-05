\set ON_ERROR_STOP on
\getenv runtime_password NOURFRAME_RUNTIME_PASSWORD
\getenv identity_password NOURFRAME_IDENTITY_PASSWORD
SELECT format('CREATE ROLE nourframe_runtime LOGIN PASSWORD %L', :'runtime_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='nourframe_runtime') \gexec
SELECT format('CREATE ROLE nourframe_identity LOGIN PASSWORD %L', :'identity_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='nourframe_identity') \gexec
CREATE SCHEMA IF NOT EXISTS keycloak AUTHORIZATION nourframe_identity;
-- Phase 1 assigned this dedicated schema to the original database administrator.
ALTER SCHEMA keycloak OWNER TO nourframe_identity;
SELECT format('ALTER %s %I.%I OWNER TO nourframe_identity',
  CASE c.relkind WHEN 'S' THEN 'SEQUENCE' WHEN 'v' THEN 'VIEW' WHEN 'm' THEN 'MATERIALIZED VIEW' ELSE 'TABLE' END,
  n.nspname,c.relname)
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='keycloak' AND c.relkind IN ('r','p','v','m','S')
  AND pg_get_userbyid(c.relowner)=current_user ORDER BY (c.relkind='S') \gexec
REVOKE ALL ON SCHEMA keycloak FROM PUBLIC;
GRANT USAGE, CREATE ON SCHEMA keycloak TO nourframe_identity;
GRANT USAGE ON SCHEMA public TO nourframe_runtime;
GRANT SELECT,INSERT,UPDATE,DELETE ON ALL TABLES IN SCHEMA public TO nourframe_runtime;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA public TO nourframe_runtime;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT,INSERT,UPDATE,DELETE ON TABLES TO nourframe_runtime;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE,SELECT ON SEQUENCES TO nourframe_runtime;
