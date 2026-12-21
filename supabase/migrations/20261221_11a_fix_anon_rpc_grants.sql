-- ILUI Stage 8/9 hotfix: remove any pre-existing direct anon grants on privileged RPCs.
-- Run AFTER 20261221_11_profiles_roles_verification.sql and BEFORE
-- 20261221_12_profile_security_audit.sql when that audit reports that anon
-- can execute a role/verification/activity/reaction RPC.
-- This does not alter rows, RLS policies, Storage policies, or table data.
BEGIN;

REVOKE ALL PRIVILEGES ON FUNCTION public.ilui_is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_admin() TO authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.ilui_is_review_moderator() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_review_moderator() TO authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.ilui_touch_profile_activity() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_touch_profile_activity() TO authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) TO authenticated;

REVOKE ALL PRIVILEGES ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) TO authenticated;

-- The reviews.id type is project-specific, so resolve the reaction RPC signature
-- from pg_proc instead of assuming uuid or bigint.
DO $repair$
DECLARE
  fn record;
  found_reaction_rpc boolean := false;
BEGIN
  FOR fn IN
    SELECT p.oid::regprocedure AS signature
      FROM pg_proc p
      JOIN pg_namespace n ON n.oid=p.pronamespace
     WHERE n.nspname='public'
       AND p.proname='ilui_toggle_review_reaction'
  LOOP
    found_reaction_rpc := true;
    EXECUTE format('REVOKE ALL PRIVILEGES ON FUNCTION %s FROM PUBLIC, anon', fn.signature);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', fn.signature);
  END LOOP;
  IF NOT found_reaction_rpc THEN
    RAISE EXCEPTION 'Expected public.ilui_toggle_review_reaction RPC was not found. Run the Stage 7 migration first.';
  END IF;
END
$repair$;

-- Fail closed if anon still has EXECUTE, and make sure signed-in users retain it.
DO $verify$
DECLARE
  fn record;
BEGIN
  FOR fn IN
    SELECT p.oid, p.oid::regprocedure AS signature
      FROM pg_proc p
      JOIN pg_namespace n ON n.oid=p.pronamespace
     WHERE n.nspname='public'
       AND p.proname IN (
         'ilui_is_admin',
         'ilui_is_review_moderator',
         'ilui_touch_profile_activity',
         'ilui_set_profile_role',
         'ilui_set_profile_verified',
         'ilui_toggle_review_reaction'
       )
  LOOP
    IF has_function_privilege('anon', fn.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'Hotfix verification failed: anon can still execute %.', fn.signature;
    END IF;
    IF NOT has_function_privilege('authenticated', fn.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'Hotfix verification failed: authenticated cannot execute %.', fn.signature;
    END IF;
  END LOOP;
END
$verify$;

NOTIFY pgrst, 'reload schema';
COMMIT;
