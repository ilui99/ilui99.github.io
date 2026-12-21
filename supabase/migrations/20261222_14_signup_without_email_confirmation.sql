-- ILUI 10.9.5: allow the trusted auth.users bootstrap trigger to create a profile
-- without auth.uid(), while keeping normal browser writes bound to auth.uid().
-- Apply once after the existing profile/role migrations. Does not delete rows or policies.
begin;

DO $$
BEGIN
  IF to_regclass('public.profiles') IS NULL THEN
    RAISE EXCEPTION 'public.profiles is missing; refusing to alter signup flow.';
  END IF;
  IF to_regprocedure('public.handle_new_user()') IS NULL THEN
    RAISE EXCEPTION 'public.handle_new_user() is missing; inspect auth.users signup trigger before applying.';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger t
    WHERE t.tgrelid='auth.users'::regclass
      AND t.tgname='on_signup'
      AND NOT t.tgisinternal
  ) THEN
    RAISE EXCEPTION 'Expected auth.users trigger on_signup was not found; refusing to create a duplicate trigger.';
  END IF;
END $$;

-- Recreate the existing SECURITY DEFINER bootstrap function. A transaction-local
-- marker is set only while this trusted function inserts the new user's profile.
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE
  previous_bootstrap text;
  generated_nick text;
BEGIN
  previous_bootstrap := current_setting('ilui.signup_profile_bootstrap', true);
  generated_nick := coalesce(
    nullif(left(trim(NEW.raw_user_meta_data->>'nick'),30),''),
    'user'||substr(NEW.id::text,1,4)
  );
  PERFORM set_config('ilui.signup_profile_bootstrap','on',true);
  INSERT INTO public.profiles(id,nick)
  VALUES(NEW.id,generated_nick)
  ON CONFLICT (id) DO NOTHING;
  PERFORM set_config('ilui.signup_profile_bootstrap',coalesce(previous_bootstrap,''),true);
  RETURN NEW;
END;
$$;
ALTER FUNCTION public.handle_new_user() OWNER TO postgres;

-- Keep the existing guard, but allow one narrowly scoped trusted path:
-- INSERT performed by the postgres-owned auth bootstrap function while its
-- private transaction-local marker is active. Browser writes still require auth.uid().
CREATE OR REPLACE FUNCTION public.ilui_guard_profile_update()
RETURNS trigger
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path=public,pg_temp
AS $$
DECLARE
  allowed_avatar_prefix text;
  trusted_signup_bootstrap boolean;
BEGIN
  trusted_signup_bootstrap :=
    TG_OP='INSERT'
    AND current_user='postgres'
    AND current_setting('ilui.signup_profile_bootstrap',true)='on';

  IF auth.uid() IS NULL AND NOT trusted_signup_bootstrap THEN
    RAISE EXCEPTION 'Authentication is required to write a profile.' USING ERRCODE='42501';
  END IF;

  IF TG_OP='INSERT' THEN
    IF NOT trusted_signup_bootstrap AND NEW.id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'A user can only create their own profile.' USING ERRCODE='42501';
    END IF;
    IF NEW.last_seen_at IS NOT NULL THEN
      RAISE EXCEPTION 'Activity timestamp is server-managed.' USING ERRCODE='42501';
    END IF;
  ELSE
    IF NEW.id IS DISTINCT FROM OLD.id OR NEW.id IS DISTINCT FROM auth.uid() THEN
      RAISE EXCEPTION 'Profile owner id is immutable.' USING ERRCODE='42501';
    END IF;
    IF NEW.last_seen_at IS DISTINCT FROM OLD.last_seen_at
       AND current_setting('ilui.profile_activity_rpc',true) IS DISTINCT FROM 'on' THEN
      RAISE EXCEPTION 'Activity timestamp is server-managed.' USING ERRCODE='42501';
    END IF;
  END IF;

  IF TG_OP='INSERT' OR NEW.avatar_url IS DISTINCT FROM OLD.avatar_url THEN
    IF NEW.avatar_url IS NOT NULL THEN
      IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'A signup bootstrap cannot set an avatar.' USING ERRCODE='42501';
      END IF;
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

COMMIT;
