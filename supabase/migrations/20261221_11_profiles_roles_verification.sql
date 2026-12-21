-- ILUI Stage 8: public profiles, profile roles, AUTHOR verification and real statistics.
-- Apply AFTER 20261221_10_reviews_replies_reactions.sql. Does not delete user rows.
begin;

DO $$
DECLARE
  profile_id_type text;
BEGIN
  IF to_regclass('public.profiles') IS NULL THEN
    RAISE EXCEPTION 'Required existing table public.profiles is missing; this migration will not create a replacement table.';
  END IF;
  IF to_regclass('public.staff') IS NULL THEN
    RAISE EXCEPTION 'Required existing table public.staff is missing.';
  END IF;
  IF to_regclass('public.reviews') IS NULL OR to_regclass('public.review_replies') IS NULL OR to_regclass('public.review_reactions') IS NULL THEN
    RAISE EXCEPTION 'Run migration 20261221_10_reviews_replies_reactions.sql exactly once before this migration.';
  END IF;
  SELECT format_type(a.atttypid,a.atttypmod) INTO profile_id_type
    FROM pg_attribute a
   WHERE a.attrelid='public.profiles'::regclass AND a.attname='id' AND a.attnum>0 AND NOT a.attisdropped;
  IF profile_id_type <> 'uuid' THEN
    RAISE EXCEPTION 'Expected profiles.id uuid, found %.',profile_id_type;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='profiles' AND column_name='nick')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='profiles' AND column_name='avatar_url')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='profiles' AND column_name='socials') THEN
    RAISE EXCEPTION 'Expected existing public.profiles columns nick and avatar_url; no schema replacement was attempted.';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM storage.buckets WHERE id='ilui-assets') THEN
    RAISE EXCEPTION 'Existing Storage bucket ilui-assets is missing. Create/restore the project bucket before running this migration.';
  END IF;
END $$;

ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS bio text NOT NULL DEFAULT '';
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS last_seen_at timestamptz;

CREATE TABLE IF NOT EXISTS public.profile_roles (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('AUTHOR','MODERATOR')),
  granted_at timestamptz NOT NULL DEFAULT now(),
  granted_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  PRIMARY KEY (user_id,role)
);
ALTER TABLE public.profile_roles ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.profile_verifications (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  granted_by uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  granted_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.profile_verifications ENABLE ROW LEVEL SECURITY;

-- Existing staff moderators are mirrored into the profile presentation table without changing staff permissions.
INSERT INTO public.profile_roles(user_id,role,granted_by)
SELECT s.user_id,'MODERATOR',NULL
  FROM public.staff s
 WHERE lower(coalesce(s.role::text,''))='moderator'
   AND EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=s.user_id)
ON CONFLICT (user_id,role) DO NOTHING;

-- Stage 9 hardening: keep existing staff data but enforce self-read and admin-only management.
-- This preserves the current admin dashboard while preventing browser-side role spoofing.
CREATE OR REPLACE FUNCTION public.ilui_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.staff s
     WHERE s.user_id=auth.uid()
       AND lower(coalesce(s.role::text,''))='admin'
  );
$$;
REVOKE ALL ON FUNCTION public.ilui_is_admin() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_admin() TO authenticated;
REVOKE ALL ON FUNCTION public.ilui_is_review_moderator() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_review_moderator() TO authenticated;
ALTER TABLE public.staff ENABLE ROW LEVEL SECURITY;
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN SELECT policyname FROM pg_policies
    WHERE schemaname='public' AND tablename='staff'
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON public.staff',rec.policyname); END LOOP;
END $$;
CREATE POLICY ilui_staff_select_self ON public.staff
  FOR SELECT TO authenticated USING (user_id=auth.uid());
CREATE POLICY ilui_staff_admin_manage ON public.staff
  FOR ALL TO authenticated USING (public.ilui_is_admin()) WITH CHECK (public.ilui_is_admin());
REVOKE ALL ON public.staff FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT,UPDATE,DELETE ON public.staff TO authenticated;

-- Role and verification changes are only possible through the SECURITY DEFINER RPCs below.
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN SELECT schemaname,tablename,policyname FROM pg_policies
    WHERE schemaname='public' AND tablename IN ('profile_roles','profile_verifications')
      AND cmd IN ('INSERT','UPDATE','DELETE','ALL')
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON %I.%I',rec.policyname,rec.schemaname,rec.tablename); END LOOP;
END $$;

-- Public read is needed to render author names, avatars, public roles and badges.
DROP POLICY IF EXISTS ilui_profile_roles_read_public ON public.profile_roles;
CREATE POLICY ilui_profile_roles_read_public ON public.profile_roles
  FOR SELECT TO anon,authenticated USING (true);
DROP POLICY IF EXISTS ilui_profile_verifications_read_public ON public.profile_verifications;
CREATE POLICY ilui_profile_verifications_read_public ON public.profile_verifications
  FOR SELECT TO anon,authenticated USING (true);

-- Keep profile edits self-service, but make activity timestamps and role metadata server-owned.
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN SELECT policyname FROM pg_policies
    WHERE schemaname='public' AND tablename='profiles' AND cmd IN ('INSERT','UPDATE','DELETE','ALL')
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON public.profiles',rec.policyname); END LOOP;
END $$;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS ilui_profiles_read_public ON public.profiles;
CREATE POLICY ilui_profiles_read_public ON public.profiles
  FOR SELECT TO anon,authenticated USING (true);
DROP POLICY IF EXISTS ilui_profiles_insert_self ON public.profiles;
CREATE POLICY ilui_profiles_insert_self ON public.profiles
  FOR INSERT TO authenticated WITH CHECK (auth.uid()=id);
DROP POLICY IF EXISTS ilui_profiles_update_self ON public.profiles;
CREATE POLICY ilui_profiles_update_self ON public.profiles
  FOR UPDATE TO authenticated USING (auth.uid()=id) WITH CHECK (auth.uid()=id);

-- Remove table-wide AND per-column legacy writes before granting only editable profile fields.
REVOKE INSERT,UPDATE,DELETE ON public.profiles FROM PUBLIC,anon,authenticated;
DO $$
DECLARE cols text;
BEGIN
  SELECT string_agg(format('%I',attname),', ' ORDER BY attnum) INTO cols
    FROM pg_attribute WHERE attrelid='public.profiles'::regclass AND attnum>0 AND NOT attisdropped;
  IF cols IS NOT NULL THEN
    EXECUTE format('REVOKE INSERT (%s) ON public.profiles FROM PUBLIC,anon,authenticated',cols);
    EXECUTE format('REVOKE UPDATE (%s) ON public.profiles FROM PUBLIC,anon,authenticated',cols);
  END IF;
END $$;
REVOKE INSERT,UPDATE,DELETE ON public.profile_roles FROM PUBLIC,anon,authenticated;
REVOKE INSERT,UPDATE,DELETE ON public.profile_verifications FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.profiles,public.profile_roles,public.profile_verifications TO anon,authenticated;
GRANT INSERT (id,nick,avatar_url,socials,bio) ON public.profiles TO authenticated;
GRANT UPDATE (nick,avatar_url,socials,bio) ON public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.ilui_guard_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path=public,pg_temp
AS $$
DECLARE
  allowed_avatar_prefix text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication is required to write a profile.' USING ERRCODE='42501';
  END IF;
  IF TG_OP='INSERT' THEN
    IF NEW.id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'A user can only create their own profile.' USING ERRCODE='42501';
    END IF;
    IF NEW.last_seen_at IS NOT NULL THEN
      RAISE EXCEPTION 'Activity timestamp is server-managed.' USING ERRCODE='42501';
    END IF;
  ELSE
    IF NEW.id IS DISTINCT FROM OLD.id THEN
      RAISE EXCEPTION 'Profile owner id is immutable.' USING ERRCODE='42501';
    END IF;
    IF NEW.last_seen_at IS DISTINCT FROM OLD.last_seen_at
       AND current_setting('ilui.profile_activity_rpc',true) IS DISTINCT FROM 'on' THEN
      RAISE EXCEPTION 'Activity timestamp is server-managed.' USING ERRCODE='42501';
    END IF;
  END IF;
  IF TG_OP='INSERT' OR NEW.avatar_url IS DISTINCT FROM OLD.avatar_url THEN
    IF NEW.avatar_url IS NOT NULL THEN
      allowed_avatar_prefix := 'https://rdkohetnpffxjditooul.supabase.co/storage/v1/object/public/ilui-assets/avatars/'||auth.uid()::text||'/';
      IF left(NEW.avatar_url,char_length(allowed_avatar_prefix))<>allowed_avatar_prefix THEN
        RAISE EXCEPTION 'Avatar must be uploaded to your own folder in ilui-assets.' USING ERRCODE='42501';
      END IF;
    END IF;
  END IF;
  IF NEW.nick IS NULL OR char_length(btrim(NEW.nick))<2 OR char_length(btrim(NEW.nick))>30 THEN
    RAISE EXCEPTION 'Nickname must contain 2–30 characters.' USING ERRCODE='22023';
  END IF;
  IF char_length(coalesce(NEW.bio,''))>240 THEN
    RAISE EXCEPTION 'Profile bio is limited to 240 characters.' USING ERRCODE='22023';
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS ilui_profiles_guard_update ON public.profiles;
DROP TRIGGER IF EXISTS ilui_profiles_guard_write ON public.profiles;
CREATE TRIGGER ilui_profiles_guard_write BEFORE INSERT OR UPDATE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION public.ilui_guard_profile_update();

CREATE OR REPLACE FUNCTION public.ilui_touch_profile_activity()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL THEN RETURN; END IF;
  PERFORM set_config('ilui.profile_activity_rpc','on',true);
  UPDATE public.profiles
     SET last_seen_at=now()
   WHERE id=auth.uid()
     AND (last_seen_at IS NULL OR last_seen_at < now()-interval '5 minutes');
END;
$$;
REVOKE ALL ON FUNCTION public.ilui_touch_profile_activity() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_touch_profile_activity() TO authenticated;

CREATE OR REPLACE FUNCTION public.ilui_set_profile_role(p_user_id uuid,p_role text,p_enabled boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.ilui_is_admin() THEN
    RAISE EXCEPTION 'Only an existing site administrator may assign profile roles.' USING ERRCODE='42501';
  END IF;
  IF p_role NOT IN ('AUTHOR','MODERATOR') THEN
    RAISE EXCEPTION 'Unsupported profile role.' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=p_user_id) THEN
    RAISE EXCEPTION 'Profile not found.' USING ERRCODE='P0002';
  END IF;
  IF p_enabled THEN
    INSERT INTO public.profile_roles(user_id,role,granted_by)
    VALUES(p_user_id,p_role,(SELECT p.id FROM public.profiles p WHERE p.id=auth.uid())) ON CONFLICT(user_id,role) DO NOTHING;
  ELSE
    DELETE FROM public.profile_roles WHERE user_id=p_user_id AND role=p_role;
  END IF;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.ilui_set_profile_verified(p_user_id uuid,p_verified boolean)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.profile_roles pr WHERE pr.user_id=auth.uid() AND pr.role='AUTHOR'
  ) THEN
    RAISE EXCEPTION 'Only a user with the AUTHOR role may grant or revoke verification.' USING ERRCODE='42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id=p_user_id) THEN
    RAISE EXCEPTION 'Profile not found.' USING ERRCODE='P0002';
  END IF;
  IF p_verified THEN
    INSERT INTO public.profile_verifications(user_id,granted_by)
    VALUES(p_user_id,auth.uid())
    ON CONFLICT(user_id) DO UPDATE SET granted_by=EXCLUDED.granted_by,granted_at=now();
  ELSE
    DELETE FROM public.profile_verifications WHERE user_id=p_user_id;
  END IF;
  RETURN true;
END;
$$;
REVOKE ALL ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.ilui_profile_stats(p_user_id uuid)
RETURNS TABLE(
  review_count bigint,
  reply_count bigint,
  received_likes bigint,
  received_dislikes bigint,
  given_likes bigint,
  given_dislikes bigint,
  average_rating numeric,
  last_seen_at timestamptz
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
  SELECT
    (SELECT count(*) FROM public.reviews r WHERE r.user_id=p_user_id),
    (SELECT count(*) FROM public.review_replies rr WHERE rr.user_id=p_user_id),
    (SELECT count(*) FROM public.review_reactions rx JOIN public.reviews r ON r.id=rx.review_id WHERE r.user_id=p_user_id AND rx.reaction='like'),
    (SELECT count(*) FROM public.review_reactions rx JOIN public.reviews r ON r.id=rx.review_id WHERE r.user_id=p_user_id AND rx.reaction='dislike'),
    (SELECT count(*) FROM public.review_reactions rx WHERE rx.user_id=p_user_id AND rx.reaction='like'),
    (SELECT count(*) FROM public.review_reactions rx WHERE rx.user_id=p_user_id AND rx.reaction='dislike'),
    coalesce((SELECT round(avg(r.rating)::numeric,2) FROM public.reviews r WHERE r.user_id=p_user_id),0),
    (SELECT p.last_seen_at FROM public.profiles p WHERE p.id=p_user_id);
$$;
REVOKE ALL ON FUNCTION public.ilui_profile_stats(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ilui_profile_stats(uuid) TO anon,authenticated;

CREATE INDEX IF NOT EXISTS profile_roles_user_role_idx ON public.profile_roles(user_id,role);
CREATE INDEX IF NOT EXISTS profile_verifications_granted_idx ON public.profile_verifications(granted_by);

-- The existing public ilui-assets bucket is reused; uploads are confined to avatars/<auth.uid()>.
DROP POLICY IF EXISTS "ilui avatar owner insert" ON storage.objects;
CREATE POLICY "ilui avatar owner insert" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id='ilui-assets' AND name LIKE 'avatars/'||auth.uid()::text||'/%');
DROP POLICY IF EXISTS "ilui avatar owner update" ON storage.objects;
CREATE POLICY "ilui avatar owner update" ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id='ilui-assets' AND name LIKE 'avatars/'||auth.uid()::text||'/%')
  WITH CHECK (bucket_id='ilui-assets' AND name LIKE 'avatars/'||auth.uid()::text||'/%');
DROP POLICY IF EXISTS "ilui avatar owner delete" ON storage.objects;
CREATE POLICY "ilui avatar owner delete" ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id='ilui-assets' AND name LIKE 'avatars/'||auth.uid()::text||'/%');


-- Restrictive boundaries also constrain any older permissive Storage policy on this bucket.
-- Other buckets are untouched. Site administrators may still upload non-avatar site assets.
DROP POLICY IF EXISTS "ilui assets write boundary insert" ON storage.objects;
CREATE POLICY "ilui assets write boundary insert" ON storage.objects
  AS RESTRICTIVE FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id <> 'ilui-assets'
    OR name LIKE 'avatars/'||auth.uid()::text||'/%'
    OR (public.ilui_is_admin() AND name NOT LIKE 'avatars/%')
  );
DROP POLICY IF EXISTS "ilui assets write boundary update" ON storage.objects;
CREATE POLICY "ilui assets write boundary update" ON storage.objects
  AS RESTRICTIVE FOR UPDATE TO authenticated
  USING (
    bucket_id <> 'ilui-assets'
    OR name LIKE 'avatars/'||auth.uid()::text||'/%'
    OR (public.ilui_is_admin() AND name NOT LIKE 'avatars/%')
  )
  WITH CHECK (
    bucket_id <> 'ilui-assets'
    OR name LIKE 'avatars/'||auth.uid()::text||'/%'
    OR (public.ilui_is_admin() AND name NOT LIKE 'avatars/%')
  );
DROP POLICY IF EXISTS "ilui assets write boundary delete" ON storage.objects;
CREATE POLICY "ilui assets write boundary delete" ON storage.objects
  AS RESTRICTIVE FOR DELETE TO authenticated
  USING (
    bucket_id <> 'ilui-assets'
    OR name LIKE 'avatars/'||auth.uid()::text||'/%'
    OR (public.ilui_is_admin() AND name NOT LIKE 'avatars/%')
  );
DROP POLICY IF EXISTS "ilui assets anonymous write boundary insert" ON storage.objects;
CREATE POLICY "ilui assets anonymous write boundary insert" ON storage.objects
  AS RESTRICTIVE FOR INSERT TO anon
  WITH CHECK (bucket_id <> 'ilui-assets');
DROP POLICY IF EXISTS "ilui assets anonymous write boundary update" ON storage.objects;
CREATE POLICY "ilui assets anonymous write boundary update" ON storage.objects
  AS RESTRICTIVE FOR UPDATE TO anon
  USING (bucket_id <> 'ilui-assets') WITH CHECK (bucket_id <> 'ilui-assets');
DROP POLICY IF EXISTS "ilui assets anonymous write boundary delete" ON storage.objects;
CREATE POLICY "ilui assets anonymous write boundary delete" ON storage.objects
  AS RESTRICTIVE FOR DELETE TO anon
  USING (bucket_id <> 'ilui-assets');

NOTIFY pgrst,'reload schema';
commit;
