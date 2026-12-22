-- ILUI STUDIO 10.9.11
-- Moderators can manage portfolio media, remove reviews, grant CLIENT/CRITIC badges,
-- and toggle verification. They cannot edit site settings, services, branding, or staff roles.
BEGIN;

CREATE OR REPLACE FUNCTION public.ilui_is_author()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $$
  SELECT EXISTS(SELECT 1 FROM public.staff s WHERE s.user_id=auth.uid() AND lower(coalesce(s.role::text,''))='admin')
      OR EXISTS(SELECT 1 FROM public.profile_roles pr WHERE pr.user_id=auth.uid() AND upper(pr.role)='AUTHOR');
$$;
CREATE OR REPLACE FUNCTION public.ilui_is_media_manager()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $$
  SELECT public.ilui_is_author()
      OR EXISTS(SELECT 1 FROM public.profile_roles pr WHERE pr.user_id=auth.uid() AND upper(pr.role)='MODERATOR')
      OR EXISTS(SELECT 1 FROM public.staff s WHERE s.user_id=auth.uid() AND lower(coalesce(s.role::text,''))='moderator');
$$;
REVOKE ALL ON FUNCTION public.ilui_is_author() FROM PUBLIC,anon;
REVOKE ALL ON FUNCTION public.ilui_is_media_manager() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_author() TO authenticated;
GRANT EXECUTE ON FUNCTION public.ilui_is_media_manager() TO authenticated;

-- Only AUTHOR/admin may appoint or remove AUTHOR/MODERATOR.
CREATE OR REPLACE FUNCTION public.ilui_set_profile_role(p_user_id uuid,p_role text,p_enabled boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.ilui_is_author() THEN
    RAISE EXCEPTION 'Only AUTHOR may assign or remove AUTHOR/MODERATOR roles.' USING ERRCODE='42501';
  END IF;
  IF upper(coalesce(p_role,'')) NOT IN ('AUTHOR','MODERATOR') THEN
    RAISE EXCEPTION 'Unsupported profile role.' USING ERRCODE='22023';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_user_id) THEN
    RAISE EXCEPTION 'Profile not found.' USING ERRCODE='P0002';
  END IF;
  IF p_enabled THEN
    INSERT INTO public.profile_roles(user_id,role,granted_by)
    VALUES(p_user_id,upper(p_role),auth.uid()) ON CONFLICT(user_id,role) DO NOTHING;
  ELSE
    DELETE FROM public.profile_roles WHERE user_id=p_user_id AND role=upper(p_role);
  END IF;
  RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_role(uuid,text,boolean) TO authenticated;

-- Moderators may verify/unverify; the badge RPC remains limited to CLIENT/CRITIC.
CREATE OR REPLACE FUNCTION public.ilui_set_profile_verified(p_user_id uuid,p_verified boolean)
RETURNS boolean LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,pg_temp AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.ilui_is_media_manager() THEN
    RAISE EXCEPTION 'AUTHOR or MODERATOR role required.' USING ERRCODE='42501';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_user_id) THEN
    RAISE EXCEPTION 'Profile not found.' USING ERRCODE='P0002';
  END IF;
  IF p_verified THEN
    INSERT INTO public.profile_verifications(user_id,granted_by)
    VALUES(p_user_id,auth.uid()) ON CONFLICT(user_id) DO UPDATE SET granted_by=EXCLUDED.granted_by,granted_at=now();
  ELSE
    DELETE FROM public.profile_verifications WHERE user_id=p_user_id;
  END IF;
  RETURN true;
END; $$;
REVOKE ALL ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_verified(uuid,boolean) TO authenticated;

-- Review deletion authority includes both profile-role moderators and legacy staff moderators.
CREATE OR REPLACE FUNCTION public.ilui_is_review_moderator()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public,pg_temp AS $$
  SELECT public.ilui_is_media_manager();
$$;
REVOKE ALL ON FUNCTION public.ilui_is_review_moderator() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_is_review_moderator() TO authenticated;

-- Scope data writes: moderators only get works and thumbnails. Authors retain full control.
DO $$ DECLARE t text; p record; BEGIN
  FOREACH t IN ARRAY ARRAY['works','thumbnails'] LOOP
    IF to_regclass('public.'||t) IS NOT NULL THEN
      EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
      FOR p IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename=t AND cmd IN ('INSERT','UPDATE','DELETE','ALL') LOOP
        EXECUTE format('DROP POLICY IF EXISTS %I ON public.%I',p.policyname,t);
      END LOOP;
      EXECUTE format('DROP POLICY IF EXISTS ilui_%I_public_read ON public.%I',t,t);
      EXECUTE format('DROP POLICY IF EXISTS ilui_%I_media_manage ON public.%I',t,t);
      EXECUTE format('CREATE POLICY ilui_%I_public_read ON public.%I FOR SELECT TO anon,authenticated USING (true)',t,t);
      EXECUTE format('CREATE POLICY ilui_%I_media_manage ON public.%I FOR ALL TO authenticated USING (public.ilui_is_media_manager()) WITH CHECK (public.ilui_is_media_manager())',t,t);
    END IF;
  END LOOP;
  IF to_regclass('public.settings') IS NOT NULL THEN
    ALTER TABLE public.settings ENABLE ROW LEVEL SECURITY;
    FOR p IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename='settings' AND cmd IN ('INSERT','UPDATE','DELETE','ALL') LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.settings',p.policyname);
    END LOOP;
    DROP POLICY IF EXISTS ilui_settings_public_read ON public.settings;
    DROP POLICY IF EXISTS ilui_settings_author_manage ON public.settings;
    CREATE POLICY ilui_settings_public_read ON public.settings FOR SELECT TO anon,authenticated USING (true);
    CREATE POLICY ilui_settings_author_manage ON public.settings FOR ALL TO authenticated USING (public.ilui_is_author()) WITH CHECK (public.ilui_is_author());
  END IF;
  IF to_regclass('public.services') IS NOT NULL THEN
    ALTER TABLE public.services ENABLE ROW LEVEL SECURITY;
    FOR p IN SELECT policyname FROM pg_policies WHERE schemaname='public' AND tablename='services' AND cmd IN ('INSERT','UPDATE','DELETE','ALL') LOOP
      EXECUTE format('DROP POLICY IF EXISTS %I ON public.services',p.policyname);
    END LOOP;
    DROP POLICY IF EXISTS ilui_services_author_manage ON public.services;
    CREATE POLICY ilui_services_author_manage ON public.services FOR ALL TO authenticated USING (public.ilui_is_author()) WITH CHECK (public.ilui_is_author());
  END IF;
END $$;

-- Branding remains AUTHOR/admin-only; remove the earlier policy that also admitted moderators.
DROP POLICY IF EXISTS "ilui branding admin insert" ON storage.objects;
DROP POLICY IF EXISTS "ilui branding admin update" ON storage.objects;
DROP POLICY IF EXISTS "ilui branding admin delete" ON storage.objects;
DROP POLICY IF EXISTS ilui_branding_author_insert ON storage.objects;
CREATE POLICY ilui_branding_author_insert ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id='ilui-assets' AND name LIKE 'branding/%' AND public.ilui_is_author());
DROP POLICY IF EXISTS ilui_branding_author_update ON storage.objects;
CREATE POLICY ilui_branding_author_update ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id='ilui-assets' AND name LIKE 'branding/%' AND public.ilui_is_author())
WITH CHECK (bucket_id='ilui-assets' AND name LIKE 'branding/%' AND public.ilui_is_author());
DROP POLICY IF EXISTS ilui_branding_author_delete ON storage.objects;
CREATE POLICY ilui_branding_author_delete ON storage.objects FOR DELETE TO authenticated
USING (bucket_id='ilui-assets' AND name LIKE 'branding/%' AND public.ilui_is_author());

-- Upload media assets for portfolio/preview management, but reserve branding and avatar paths.
DROP POLICY IF EXISTS ilui_scoped_media_upload ON storage.objects;
CREATE POLICY ilui_scoped_media_upload ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id='ilui-assets' AND name NOT LIKE 'avatars/%' AND name NOT LIKE 'branding/%' AND public.ilui_is_media_manager());
DROP POLICY IF EXISTS ilui_scoped_media_update ON storage.objects;
CREATE POLICY ilui_scoped_media_update ON storage.objects FOR UPDATE TO authenticated
USING (bucket_id='ilui-assets' AND name NOT LIKE 'avatars/%' AND name NOT LIKE 'branding/%' AND public.ilui_is_media_manager())
WITH CHECK (bucket_id='ilui-assets' AND name NOT LIKE 'avatars/%' AND name NOT LIKE 'branding/%' AND public.ilui_is_media_manager());
DROP POLICY IF EXISTS ilui_scoped_media_delete ON storage.objects;
CREATE POLICY ilui_scoped_media_delete ON storage.objects FOR DELETE TO authenticated
USING (bucket_id='ilui-assets' AND name NOT LIKE 'avatars/%' AND name NOT LIKE 'branding/%' AND public.ilui_is_media_manager());

COMMIT;
