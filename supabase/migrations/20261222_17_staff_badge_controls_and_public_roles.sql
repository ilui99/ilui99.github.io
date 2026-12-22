-- ILUI 10.9.9: expose only public staff role labels and let authenticated AUTHOR/MODERATOR
-- grant/revoke visual CLIENT/CRITIC badges. No staff permissions or RLS policies are weakened.
BEGIN;
DO $$
BEGIN
  IF to_regclass('public.staff') IS NULL OR to_regclass('public.profile_roles') IS NULL OR to_regclass('public.profile_badges') IS NULL THEN
    RAISE EXCEPTION 'Required existing tables staff, profile_roles and profile_badges are missing. Apply existing migrations 11 and 15 first; do not rerun them here.';
  END IF;
END $$;

CREATE OR REPLACE FUNCTION public.ilui_public_staff_roles(p_user_ids uuid[])
RETURNS TABLE(user_id uuid, role text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
  SELECT s.user_id,
         CASE lower(coalesce(s.role::text,''))
           WHEN 'admin' THEN 'AUTHOR'
           WHEN 'moderator' THEN 'MODERATOR'
         END AS role
    FROM public.staff s
   WHERE s.user_id = ANY(coalesce(p_user_ids, ARRAY[]::uuid[]))
     AND lower(coalesce(s.role::text,'')) IN ('admin','moderator');
$$;
REVOKE ALL ON FUNCTION public.ilui_public_staff_roles(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ilui_public_staff_roles(uuid[]) TO anon,authenticated;

CREATE OR REPLACE FUNCTION public.ilui_set_profile_badge(p_user_id uuid,p_badge text,p_enabled boolean)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path=public,pg_temp
AS $$
DECLARE v_badge text := upper(coalesce(p_badge,''));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501';
  END IF;
  IF p_user_id IS NULL OR v_badge NOT IN ('CLIENT','CRITIC') THEN
    RAISE EXCEPTION 'Only CLIENT or CRITIC can be managed' USING ERRCODE='22023';
  END IF;
  IF NOT (
    EXISTS (SELECT 1 FROM public.profile_roles pr WHERE pr.user_id=auth.uid() AND pr.role IN ('AUTHOR','MODERATOR'))
    OR EXISTS (SELECT 1 FROM public.staff st WHERE st.user_id=auth.uid() AND lower(coalesce(st.role::text,'')) IN ('admin','moderator'))
  ) THEN
    RAISE EXCEPTION 'AUTHOR or MODERATOR role required' USING ERRCODE='42501';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id=p_user_id) THEN
    RAISE EXCEPTION 'Target profile not found' USING ERRCODE='P0002';
  END IF;
  IF coalesce(p_enabled,false) THEN
    INSERT INTO public.profile_badges(user_id,badge,granted_by)
    VALUES(p_user_id,v_badge,auth.uid())
    ON CONFLICT(user_id,badge) DO UPDATE SET granted_by=excluded.granted_by,granted_at=now();
  ELSE
    DELETE FROM public.profile_badges WHERE user_id=p_user_id AND badge=v_badge;
  END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.ilui_set_profile_badge(uuid,text,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.ilui_set_profile_badge(uuid,text,boolean) TO authenticated;
COMMIT;
