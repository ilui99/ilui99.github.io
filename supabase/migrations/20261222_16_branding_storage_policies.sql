-- ILUI STUDIO 10.9.6
-- Permit only trusted editorial roles to upload site-wide branding assets.
-- This does not broaden avatar access or change the bucket visibility.
BEGIN;

DROP POLICY IF EXISTS "ilui branding admin insert" ON storage.objects;
CREATE POLICY "ilui branding admin insert"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
  bucket_id = 'ilui-assets'
  AND name LIKE 'branding/%'
  AND (
    EXISTS (
      SELECT 1 FROM public.staff s
      WHERE s.user_id = auth.uid() AND lower(s.role) = 'admin'
    )
    OR EXISTS (
      SELECT 1 FROM public.profile_roles pr
      WHERE pr.user_id = auth.uid() AND upper(pr.role) IN ('AUTHOR','MODERATOR')
    )
  )
);

DROP POLICY IF EXISTS "ilui branding admin update" ON storage.objects;
CREATE POLICY "ilui branding admin update"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
  bucket_id = 'ilui-assets'
  AND name LIKE 'branding/%'
  AND (
    EXISTS (
      SELECT 1 FROM public.staff s
      WHERE s.user_id = auth.uid() AND lower(s.role) = 'admin'
    )
    OR EXISTS (
      SELECT 1 FROM public.profile_roles pr
      WHERE pr.user_id = auth.uid() AND upper(pr.role) IN ('AUTHOR','MODERATOR')
    )
  )
)
WITH CHECK (
  bucket_id = 'ilui-assets'
  AND name LIKE 'branding/%'
  AND (
    EXISTS (
      SELECT 1 FROM public.staff s
      WHERE s.user_id = auth.uid() AND lower(s.role) = 'admin'
    )
    OR EXISTS (
      SELECT 1 FROM public.profile_roles pr
      WHERE pr.user_id = auth.uid() AND upper(pr.role) IN ('AUTHOR','MODERATOR')
    )
  )
);

DROP POLICY IF EXISTS "ilui branding admin delete" ON storage.objects;
CREATE POLICY "ilui branding admin delete"
ON storage.objects
FOR DELETE
TO authenticated
USING (
  bucket_id = 'ilui-assets'
  AND name LIKE 'branding/%'
  AND (
    EXISTS (
      SELECT 1 FROM public.staff s
      WHERE s.user_id = auth.uid() AND lower(s.role) = 'admin'
    )
    OR EXISTS (
      SELECT 1 FROM public.profile_roles pr
      WHERE pr.user_id = auth.uid() AND upper(pr.role) IN ('AUTHOR','MODERATOR')
    )
  )
);

COMMIT;
