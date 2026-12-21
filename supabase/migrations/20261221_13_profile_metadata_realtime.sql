-- ILUI 10.9.2: enable live refresh for public role and verification badges.
-- Idempotent. Does not modify rows, grants, policies, or table definitions.
-- Run AFTER migrations 20261221_11_profiles_roles_verification.sql and 20261221_11a_fix_anon_rpc_grants.sql.
BEGIN;
DO $migration$
BEGIN
  IF to_regclass('public.profile_roles') IS NULL OR to_regclass('public.profile_verifications') IS NULL THEN
    RAISE EXCEPTION 'Run the ILUI profile migration before enabling profile metadata Realtime.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname='supabase_realtime') THEN
    RAISE NOTICE 'Publication supabase_realtime is not present; live role refresh is unavailable. The frontend will refresh role metadata when the tab regains focus or the page is reloaded.';
    RETURN;
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='profile_roles'
  ) THEN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.profile_roles';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
     WHERE pubname='supabase_realtime' AND schemaname='public' AND tablename='profile_verifications'
  ) THEN
    EXECUTE 'ALTER PUBLICATION supabase_realtime ADD TABLE public.profile_verifications';
  END IF;
END
$migration$;
COMMIT;
