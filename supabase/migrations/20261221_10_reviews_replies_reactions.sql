-- ILUI 10.9.1 Stage 6–7: secure reviews, threaded replies and reactions.
-- Run once in Supabase Dashboard -> SQL Editor. GitHub Pages does not execute SQL migrations.

DO $$
DECLARE
  review_id_type text;
  rec record;
BEGIN
  IF to_regclass('public.reviews') IS NULL THEN
    RAISE EXCEPTION 'public.reviews does not exist; the existing reviews table is required.';
  END IF;

  SELECT format_type(a.atttypid, a.atttypmod)
    INTO review_id_type
    FROM pg_attribute a
   WHERE a.attrelid = 'public.reviews'::regclass
     AND a.attname = 'id' AND a.attnum > 0 AND NOT a.attisdropped;
  IF review_id_type IS NULL THEN
    RAISE EXCEPTION 'Could not determine public.reviews.id type.';
  END IF;

  -- Allow several reviews by one user in the same category.
  FOR rec IN
    SELECT c.conname
      FROM pg_constraint c
     WHERE c.conrelid = 'public.reviews'::regclass AND c.contype = 'u'
       AND (SELECT array_agg(a.attname::text ORDER BY a.attname::text)
              FROM unnest(c.conkey) AS k(attnum)
              JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=k.attnum)
           = ARRAY['kind','user_id']::text[]
  LOOP
    EXECUTE format('ALTER TABLE public.reviews DROP CONSTRAINT %I', rec.conname);
  END LOOP;

  -- Also remove a standalone matching unique index (not owned by a constraint).
  FOR rec IN
    SELECT ns.nspname AS schema_name, ic.relname AS index_name
      FROM pg_index i
      JOIN pg_class ic ON ic.oid=i.indexrelid
      JOIN pg_namespace ns ON ns.oid=ic.relnamespace
     WHERE i.indrelid='public.reviews'::regclass
       AND i.indisunique AND NOT i.indisprimary AND i.indnkeyatts=2
       AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid=i.indexrelid)
       AND (SELECT array_agg(a.attname::text ORDER BY a.attname::text)
              FROM unnest(i.indkey) WITH ORDINALITY AS k(attnum, ord)
              JOIN pg_attribute a ON a.attrelid=i.indrelid AND a.attnum=k.attnum
             WHERE k.ord <= i.indnkeyatts)
           = ARRAY['kind','user_id']::text[]
  LOOP
    EXECUTE format('DROP INDEX IF EXISTS %I.%I', rec.schema_name, rec.index_name);
  END LOOP;

  ALTER TABLE public.reviews ADD COLUMN IF NOT EXISTS edited_at timestamptz;
  ALTER TABLE public.reviews ADD COLUMN IF NOT EXISTS edited_by uuid;

  EXECUTE format($ddl$
    CREATE TABLE IF NOT EXISTS public.review_replies (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      review_id %s NOT NULL REFERENCES public.reviews(id) ON DELETE CASCADE,
      parent_id uuid REFERENCES public.review_replies(id) ON DELETE CASCADE,
      user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
      reply_to_user_id uuid,
      body text NOT NULL,
      created_at timestamptz NOT NULL DEFAULT now(),
      edited_at timestamptz,
      CONSTRAINT review_replies_body_length CHECK (char_length(btrim(regexp_replace(body, '<[^>]*>', '', 'g'))) BETWEEN 1 AND 2000)
    )
  $ddl$, review_id_type);

  EXECUTE format($ddl$
    CREATE TABLE IF NOT EXISTS public.review_reactions (
      id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
      review_id %s NOT NULL REFERENCES public.reviews(id) ON DELETE CASCADE,
      user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
      reaction text NOT NULL CHECK (reaction IN ('like','dislike')),
      created_at timestamptz NOT NULL DEFAULT now(),
      CONSTRAINT review_reactions_one_per_user UNIQUE (review_id, user_id)
    )
  $ddl$, review_id_type);

  -- Atomic toggle RPC; the review ID type follows the existing reviews table.
  EXECUTE format($fn$
    CREATE OR REPLACE FUNCTION public.ilui_toggle_review_reaction(p_review_id %s, p_reaction text)
    RETURNS text
    LANGUAGE plpgsql
    SECURITY DEFINER
    SET search_path = public, pg_temp
    AS $body$
    DECLARE
      current_reaction text;
    BEGIN
      IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Sign in to react to a review.' USING ERRCODE='42501';
      END IF;
      IF p_reaction IS NULL OR p_reaction NOT IN ('like','dislike') THEN
        RAISE EXCEPTION 'Reaction must be like or dislike.' USING ERRCODE='22023';
      END IF;
      PERFORM pg_advisory_xact_lock(hashtextextended(p_review_id::text || ':' || auth.uid()::text, 0));
      PERFORM 1 FROM public.reviews WHERE id=p_review_id;
      IF NOT FOUND THEN
        RAISE EXCEPTION 'Review not found.' USING ERRCODE='P0002';
      END IF;

      SELECT reaction INTO current_reaction
        FROM public.review_reactions
       WHERE review_id=p_review_id AND user_id=auth.uid()
       FOR UPDATE;

      IF current_reaction=p_reaction THEN
        DELETE FROM public.review_reactions
         WHERE review_id=p_review_id AND user_id=auth.uid();
        RETURN NULL;
      END IF;

      INSERT INTO public.review_reactions(review_id,user_id,reaction)
      VALUES(p_review_id,auth.uid(),p_reaction)
      ON CONFLICT (review_id,user_id)
      DO UPDATE SET reaction=EXCLUDED.reaction;
      RETURN p_reaction;
    END;
    $body$;
  $fn$, review_id_type);
  EXECUTE format('REVOKE ALL ON FUNCTION public.ilui_toggle_review_reaction(%s,text) FROM PUBLIC', review_id_type);
  EXECUTE format('GRANT EXECUTE ON FUNCTION public.ilui_toggle_review_reaction(%s,text) TO authenticated', review_id_type);
END $$;

CREATE INDEX IF NOT EXISTS review_replies_review_created_idx ON public.review_replies(review_id, created_at);
CREATE INDEX IF NOT EXISTS review_replies_parent_idx ON public.review_replies(parent_id);
CREATE INDEX IF NOT EXISTS review_reactions_review_type_idx ON public.review_reactions(review_id, reaction);

CREATE OR REPLACE FUNCTION public.ilui_is_review_moderator()
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.staff s
    WHERE s.user_id = auth.uid()
      AND lower(coalesce(s.role::text,'')) IN ('admin','moderator')
  );
$$;
REVOKE ALL ON FUNCTION public.ilui_is_review_moderator() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.ilui_is_review_moderator() TO anon, authenticated;

CREATE OR REPLACE FUNCTION public.ilui_guard_review_write()
RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
DECLARE
  clean_body text;
BEGIN
  clean_body := btrim(regexp_replace(coalesce(NEW.body,''), '<[^>]*>', '', 'g'));
  IF char_length(clean_body) < 1 OR char_length(clean_body) > 4000 THEN
    RAISE EXCEPTION 'Review text must contain 1–4000 characters.' USING ERRCODE='22023';
  END IF;
  IF NEW.rating IS NULL OR NEW.rating < 1 OR NEW.rating > 5 OR NEW.rating::numeric <> trunc(NEW.rating::numeric) THEN
    RAISE EXCEPTION 'Review rating must be an integer between 1 and 5.' USING ERRCODE='22023';
  END IF;

  IF TG_OP='INSERT' THEN
    NEW.edited_at := NULL;
    NEW.edited_by := NULL;
  ELSE
    IF NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.kind IS DISTINCT FROM OLD.kind
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
      RAISE EXCEPTION 'Review owner, category and creation date are immutable.' USING ERRCODE='42501';
    END IF;
    -- Clients cannot forge edit metadata even if they try to include it in an update.
    NEW.edited_at := OLD.edited_at;
    NEW.edited_by := OLD.edited_by;
    IF NEW.rating IS DISTINCT FROM OLD.rating OR NEW.body IS DISTINCT FROM OLD.body THEN
      NEW.edited_at := now();
      NEW.edited_by := auth.uid();
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS ilui_reviews_guard_update ON public.reviews;
DROP TRIGGER IF EXISTS ilui_reviews_guard_write ON public.reviews;
CREATE TRIGGER ilui_reviews_guard_write
BEFORE INSERT OR UPDATE ON public.reviews
FOR EACH ROW EXECUTE FUNCTION public.ilui_guard_review_write();

CREATE OR REPLACE FUNCTION public.ilui_guard_reply()
RETURNS trigger
LANGUAGE plpgsql SECURITY INVOKER
SET search_path = public, pg_temp
AS $$
DECLARE
  parent_review_id public.reviews.id%TYPE;
  parent_user_id uuid;
  review_author_id uuid;
  clean_body text;
BEGIN
  clean_body := btrim(regexp_replace(coalesce(NEW.body,''), '<[^>]*>', '', 'g'));
  IF char_length(clean_body) < 1 OR char_length(clean_body) > 2000 THEN
    RAISE EXCEPTION 'Reply text must contain 1–2000 characters.' USING ERRCODE='22023';
  END IF;

  IF TG_OP='UPDATE' THEN
    IF NEW.user_id IS DISTINCT FROM OLD.user_id
       OR NEW.review_id IS DISTINCT FROM OLD.review_id
       OR NEW.parent_id IS DISTINCT FROM OLD.parent_id
       OR NEW.reply_to_user_id IS DISTINCT FROM OLD.reply_to_user_id
       OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
      RAISE EXCEPTION 'Reply owner, mention and thread are immutable.' USING ERRCODE='42501';
    END IF;
    NEW.edited_at := OLD.edited_at;
    IF NEW.body IS DISTINCT FROM OLD.body THEN NEW.edited_at := now(); END IF;
    RETURN NEW;
  END IF;

  NEW.edited_at := NULL;
  SELECT user_id INTO review_author_id FROM public.reviews WHERE id=NEW.review_id;
  IF review_author_id IS NULL THEN RAISE EXCEPTION 'Review not found.'; END IF;
  IF NEW.parent_id IS NOT NULL THEN
    SELECT review_id, user_id INTO parent_review_id, parent_user_id
      FROM public.review_replies WHERE id=NEW.parent_id;
    IF parent_review_id IS NULL OR parent_review_id IS DISTINCT FROM NEW.review_id THEN
      RAISE EXCEPTION 'A reply can only be nested under a reply in the same review.';
    END IF;
    IF NEW.reply_to_user_id IS NOT NULL AND NEW.reply_to_user_id IS DISTINCT FROM parent_user_id THEN
      RAISE EXCEPTION 'Mention target does not match the parent reply.';
    END IF;
    NEW.reply_to_user_id := parent_user_id;
  ELSE
    IF NEW.reply_to_user_id IS NOT NULL AND NEW.reply_to_user_id IS DISTINCT FROM review_author_id THEN
      RAISE EXCEPTION 'A top-level reply must mention the review author.';
    END IF;
    NEW.reply_to_user_id := review_author_id;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS ilui_review_replies_guard ON public.review_replies;
CREATE TRIGGER ilui_review_replies_guard
BEFORE INSERT OR UPDATE ON public.review_replies
FOR EACH ROW EXECUTE FUNCTION public.ilui_guard_reply();

-- Keep read policies, but remove ALL/write policies so an old permissive rule cannot bypass ownership.
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN
    SELECT policyname FROM pg_policies
     WHERE schemaname='public' AND tablename='reviews' AND cmd <> 'SELECT'
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON public.reviews', rec.policyname); END LOOP;
END $$;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS ilui_reviews_read_public ON public.reviews;
DROP POLICY IF EXISTS ilui_reviews_insert_owner ON public.reviews;
DROP POLICY IF EXISTS ilui_reviews_update_owner_only ON public.reviews;
DROP POLICY IF EXISTS ilui_reviews_delete_owner_or_moderator ON public.reviews;
CREATE POLICY ilui_reviews_read_public ON public.reviews FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY ilui_reviews_insert_owner ON public.reviews FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);
CREATE POLICY ilui_reviews_update_owner_only ON public.reviews FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY ilui_reviews_delete_owner_or_moderator ON public.reviews FOR DELETE TO authenticated USING (auth.uid() = user_id OR public.ilui_is_review_moderator());

ALTER TABLE public.review_replies ENABLE ROW LEVEL SECURITY;
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN
    SELECT policyname FROM pg_policies
     WHERE schemaname='public' AND tablename='review_replies' AND cmd <> 'SELECT'
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON public.review_replies', rec.policyname); END LOOP;
END $$;
DROP POLICY IF EXISTS ilui_review_replies_read ON public.review_replies;
CREATE POLICY ilui_review_replies_read ON public.review_replies FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY ilui_review_replies_insert_owner ON public.review_replies FOR INSERT TO authenticated WITH CHECK (auth.uid() = user_id);
CREATE POLICY ilui_review_replies_update_owner ON public.review_replies FOR UPDATE TO authenticated USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY ilui_review_replies_delete_owner_or_moderator ON public.review_replies FOR DELETE TO authenticated USING (auth.uid() = user_id OR public.ilui_is_review_moderator());

ALTER TABLE public.review_reactions ENABLE ROW LEVEL SECURITY;
DO $$
DECLARE rec record;
BEGIN
  FOR rec IN
    SELECT policyname FROM pg_policies
     WHERE schemaname='public' AND tablename='review_reactions' AND cmd <> 'SELECT'
  LOOP EXECUTE format('DROP POLICY IF EXISTS %I ON public.review_reactions', rec.policyname); END LOOP;
END $$;
DROP POLICY IF EXISTS ilui_review_reactions_read ON public.review_reactions;
CREATE POLICY ilui_review_reactions_read ON public.review_reactions FOR SELECT TO anon, authenticated USING (true);

-- Least-privilege grants: clear old table AND column grants before granting the minimal columns.
DO $$
DECLARE cols text;
BEGIN
  REVOKE INSERT, UPDATE, DELETE ON public.reviews FROM PUBLIC, anon, authenticated;
  SELECT string_agg(format('%I', attname), ', ' ORDER BY attnum) INTO cols
    FROM pg_attribute WHERE attrelid='public.reviews'::regclass AND attnum>0 AND NOT attisdropped;
  IF cols IS NOT NULL THEN
    EXECUTE format('REVOKE INSERT (%s) ON public.reviews FROM PUBLIC, anon, authenticated', cols);
    EXECUTE format('REVOKE UPDATE (%s) ON public.reviews FROM PUBLIC, anon, authenticated', cols);
  END IF;
  GRANT INSERT (user_id, kind, rating, body) ON public.reviews TO authenticated;
  GRANT UPDATE (rating, body) ON public.reviews TO authenticated;
  GRANT DELETE ON public.reviews TO authenticated;

  REVOKE INSERT, UPDATE, DELETE ON public.review_replies FROM PUBLIC, anon, authenticated;
  SELECT string_agg(format('%I', attname), ', ' ORDER BY attnum) INTO cols
    FROM pg_attribute WHERE attrelid='public.review_replies'::regclass AND attnum>0 AND NOT attisdropped;
  IF cols IS NOT NULL THEN
    EXECUTE format('REVOKE INSERT (%s) ON public.review_replies FROM PUBLIC, anon, authenticated', cols);
    EXECUTE format('REVOKE UPDATE (%s) ON public.review_replies FROM PUBLIC, anon, authenticated', cols);
  END IF;
  GRANT INSERT (review_id, parent_id, reply_to_user_id, user_id, body) ON public.review_replies TO authenticated;
  GRANT UPDATE (body) ON public.review_replies TO authenticated;
  GRANT DELETE ON public.review_replies TO authenticated;

  REVOKE INSERT, UPDATE, DELETE ON public.review_reactions FROM PUBLIC, anon, authenticated;
  SELECT string_agg(format('%I', attname), ', ' ORDER BY attnum) INTO cols
    FROM pg_attribute WHERE attrelid='public.review_reactions'::regclass AND attnum>0 AND NOT attisdropped;
  IF cols IS NOT NULL THEN
    EXECUTE format('REVOKE INSERT (%s) ON public.review_reactions FROM PUBLIC, anon, authenticated', cols);
    EXECUTE format('REVOKE UPDATE (%s) ON public.review_reactions FROM PUBLIC, anon, authenticated', cols);
  END IF;
END $$;
GRANT SELECT ON public.reviews, public.review_replies, public.review_reactions TO anon, authenticated;

NOTIFY pgrst, 'reload schema';
