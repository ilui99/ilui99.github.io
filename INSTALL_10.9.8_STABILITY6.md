# Install ILUI STUDIO 10.9.8 Stability Fix Pack 6

1. Back up the current repository folder.
2. Extract this ZIP directly into the repository root and replace files. Keep `.git`.
3. Commit and Push through GitHub Desktop.
4. Open `/`, `/previews/`, and `/order/` (note the trailing slash on the two clean routes).
5. After publication, press Ctrl+F5 once to bypass local browser cache.

No Supabase migration is required for this visual/runtime patch.

CLIENT/CRITIC request submission requires the existing migration `supabase/migrations/20261222_15_visual_profile_badges.sql`. Apply it once only if it has not already been applied; do not rerun older migrations.

The link editor stores public links in the existing `settings` row with key `site`. If it reports that Supabase refused the write, inspect the existing staff/author policy for `settings`; do not disable RLS.
