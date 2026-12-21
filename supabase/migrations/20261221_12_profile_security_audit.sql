-- ILUI Stage 9: read-only security assertions for the review/profile additions.
-- Apply AFTER 20261221_10 and 20261221_11. This file does not mutate rows, policies or grants.
DO $$
DECLARE
  t text;
  fn record;
BEGIN
  FOREACH t IN ARRAY ARRAY['profiles','staff','reviews','review_replies','review_reactions','profile_roles','profile_verifications'] LOOP
    IF to_regclass('public.'||t) IS NULL THEN
      RAISE EXCEPTION 'Security audit failed: public.% is missing.',t;
    END IF;
    IF NOT EXISTS (
      SELECT 1 FROM pg_class c WHERE c.oid=to_regclass('public.'||t) AND c.relrowsecurity
    ) THEN
      RAISE EXCEPTION 'Security audit failed: RLS is not enabled on public.%',t;
    END IF;
  END LOOP;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='staff' AND policyname='ilui_staff_select_self' AND cmd='SELECT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='staff' AND policyname='ilui_staff_admin_manage' AND cmd='ALL') THEN
    RAISE EXCEPTION 'Security audit failed: staff must have self-read and admin-only management policies.';
  END IF;
  IF has_table_privilege('anon','public.staff','INSERT') OR has_table_privilege('anon','public.staff','UPDATE') OR has_table_privilege('anon','public.staff','DELETE') THEN
    RAISE EXCEPTION 'Security audit failed: anonymous staff mutation privileges exist.';
  END IF;
  IF has_function_privilege('anon','public.ilui_is_admin()','EXECUTE') THEN
    RAISE EXCEPTION 'Security audit failed: anonymous users can execute the admin check helper.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='reviews' AND policyname='ilui_reviews_update_owner_only' AND cmd='UPDATE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='reviews' AND policyname='ilui_reviews_insert_owner' AND cmd='INSERT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='review_replies' AND policyname='ilui_review_replies_update_owner' AND cmd='UPDATE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='review_replies' AND policyname='ilui_review_replies_insert_owner' AND cmd='INSERT') THEN
    RAISE EXCEPTION 'Security audit failed: review/reply owner-only insert and edit policies are missing.';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='review_reactions' AND cmd IN ('INSERT','UPDATE','DELETE','ALL')) THEN
    RAISE EXCEPTION 'Security audit failed: direct reaction mutation policy exists; reactions must use the atomic RPC.';
  END IF;
  IF has_table_privilege('anon','public.reviews','INSERT') OR has_table_privilege('anon','public.reviews','UPDATE') OR has_table_privilege('anon','public.review_replies','INSERT') OR has_table_privilege('anon','public.review_replies','UPDATE') OR has_table_privilege('anon','public.review_reactions','INSERT') OR has_table_privilege('anon','public.review_reactions','UPDATE') OR has_table_privilege('anon','public.review_reactions','DELETE') THEN
    RAISE EXCEPTION 'Security audit failed: anonymous review/reply/reaction write privileges exist.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='profiles' AND policyname='ilui_profiles_update_self' AND cmd='UPDATE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='profiles' AND policyname='ilui_profiles_insert_self' AND cmd='INSERT') THEN
    RAISE EXCEPTION 'Security audit failed: self-only profile insert/update policies are missing.';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename IN ('profile_roles','profile_verifications') AND cmd IN ('INSERT','UPDATE','DELETE','ALL')) THEN
    RAISE EXCEPTION 'Security audit failed: direct role/verification write policy exists.';
  END IF;
  IF has_column_privilege('authenticated','public.profiles','last_seen_at','UPDATE') THEN
    RAISE EXCEPTION 'Security audit failed: authenticated users have direct UPDATE permission on profiles.last_seen_at.';
  END IF;
  IF has_table_privilege('authenticated','public.profile_roles','INSERT')
     OR has_table_privilege('authenticated','public.profile_roles','UPDATE')
     OR has_table_privilege('authenticated','public.profile_roles','DELETE') THEN
    RAISE EXCEPTION 'Security audit failed: profile_roles has direct client write grants.';
  END IF;
  IF has_table_privilege('authenticated','public.profile_verifications','INSERT')
     OR has_table_privilege('authenticated','public.profile_verifications','UPDATE')
     OR has_table_privilege('authenticated','public.profile_verifications','DELETE') THEN
    RAISE EXCEPTION 'Security audit failed: profile_verifications has direct client write grants.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id='ilui-assets' AND public=true) THEN
    RAISE EXCEPTION 'Security audit failed: existing ilui-assets bucket must remain public-read for profile avatars.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_class c WHERE c.oid='storage.objects'::regclass AND c.relrowsecurity) THEN
    RAISE EXCEPTION 'Security audit failed: RLS is not enabled on storage.objects.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui avatar owner insert' AND cmd='INSERT' AND with_check ILIKE '%auth.uid()%')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui avatar owner update' AND cmd='UPDATE' AND qual ILIKE '%auth.uid()%' AND with_check ILIKE '%auth.uid()%')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui avatar owner delete' AND cmd='DELETE' AND qual ILIKE '%auth.uid()%') THEN
    RAISE EXCEPTION 'Security audit failed: owner-scoped avatar Storage policies are incomplete.';
  END IF;


  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets write boundary insert' AND permissive='RESTRICTIVE' AND cmd='INSERT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets write boundary update' AND permissive='RESTRICTIVE' AND cmd='UPDATE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets write boundary delete' AND permissive='RESTRICTIVE' AND cmd='DELETE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets anonymous write boundary insert' AND permissive='RESTRICTIVE' AND cmd='INSERT')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets anonymous write boundary update' AND permissive='RESTRICTIVE' AND cmd='UPDATE')
     OR NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='ilui assets anonymous write boundary delete' AND permissive='RESTRICTIVE' AND cmd='DELETE') THEN
    RAISE EXCEPTION 'Security audit failed: restrictive Storage write boundaries for ilui-assets are missing.';
  END IF;

  FOR fn IN
    SELECT p.oid::regprocedure AS signature,p.prosecdef,p.proconfig
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
     WHERE n.nspname='public' AND p.proname IN ('ilui_touch_profile_activity','ilui_set_profile_role','ilui_set_profile_verified','ilui_profile_stats','ilui_toggle_review_reaction','ilui_is_admin','ilui_is_review_moderator')
  LOOP
    IF NOT fn.prosecdef THEN
      RAISE EXCEPTION 'Security audit failed: % must run SECURITY DEFINER.',fn.signature;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM unnest(coalesce(fn.proconfig,ARRAY[]::text[])) AS c WHERE c LIKE 'search_path=public%') THEN
      RAISE EXCEPTION 'Security audit failed: % has no fixed safe search_path.',fn.signature;
    END IF;
  END LOOP;

  IF has_function_privilege('anon','public.ilui_set_profile_role(uuid,text,boolean)','EXECUTE')
     OR has_function_privilege('anon','public.ilui_set_profile_verified(uuid,boolean)','EXECUTE')
     OR has_function_privilege('anon','public.ilui_is_review_moderator()','EXECUTE')
     OR has_function_privilege('anon','public.ilui_touch_profile_activity()','EXECUTE')
     OR EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='ilui_toggle_review_reaction' AND has_function_privilege('anon',p.oid,'EXECUTE')) THEN
    RAISE EXCEPTION 'Security audit failed: anonymous role/verification RPC execution is permitted.';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='public' AND tablename='review_reactions' AND cmd='SELECT') THEN
    RAISE EXCEPTION 'Security audit failed: public read access to real reactions is missing.';
  END IF;
  IF has_table_privilege('authenticated','public.profiles','INSERT') OR has_table_privilege('authenticated','public.profiles','UPDATE') THEN
    RAISE EXCEPTION 'Security audit failed: unexpected table-wide profile write grant exists.';
  END IF;
  RAISE NOTICE 'ILUI Stage 9 audit passed: RLS, self-only profile writes, protected role/verification metadata, avatar folder policies and SECURITY DEFINER search paths were verified.';
END $$;
