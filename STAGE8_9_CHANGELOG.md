# ILUI 10.9.1 — Stage 8–9 and fixes to Stage 4–7

## Fixes based on the latest review screenshots

- Review author layout now deliberately renders one main author avatar and a text-only nickname link. The compact avatars with a small heart badge are reserved for real users who liked the review and are positioned in the reaction/action area.
- Replies and nested reply branches use height/opacity/translate transitions. Reaction buttons use a short press animation; the liker avatar stack pops in softly.
- The review composer retains one `Aa` control. It expands the formatting and emoji tools inside the lower edge of the same composer, below the editable text area. The toolbar does not cover the text.
- `@nickname` mentions are rendered as a sanitized, theme-accented inline token.
- The editor save/history dock remains attached to the editor session. On narrow screens it becomes a separate fixed bottom strip rather than covering the editor's controls.
- The homepage base character `#base` is enabled as an editor-selectable/movable image while edit mode is active.

## Pages and responsive behavior

- `/previews` and `/order` remain hidden while their live page data is initialized. The user sees a neutral loading label instead of a flash of the pre-initialized page. On initialization failure, the page reveals an explicit error/retry state; it does not silently reveal the intermediate markup after a timer.
- The `/previews` data query renders only published records. Duplicate IDs and duplicate image URLs are filtered. Administrator mode adds administrative controls but does not widen the public gallery data set.
- Cache-busting versions were incremented to `10.9.1-stage8-9-r4`.
- Added baseline narrow-screen rules for navigation, cards, reviews, forms, editor controls and the save dock. A final device/browser pass is still needed once the feature set is frozen.

## Stage 8 — profiles, roles and verification

- Public profile cards use the actual `profiles` record and actual role/verification records; no sample accounts, names, avatars or counters are seeded.
- Profile editing supports nickname, bio and social links. Avatar selection validates PNG/JPEG/WEBP and a 5 MB client limit; the user can crop/zoom/position the image before a 512×512 WEBP upload to the existing `ilui-assets/avatars/<auth.uid()>/` path.
- Profile cards show actual review/reply/reaction aggregates from `ilui_profile_stats` and activity from the server-maintained `last_seen_at` timestamp.
- `AUTHOR` and `MODERATOR` have separate badge styles. Role assignment is performed by an RPC that checks an existing administrator. Verification is granted/revoked only through an RPC that checks the caller's `AUTHOR` role.

## Stage 9 — Supabase hardening

- Added migration `20261221_11_profiles_roles_verification.sql`. It has preflight checks for the existing `profiles`, `staff`, reviews/replies/reactions and Storage bucket. It adds profile fields and role/verification metadata without deleting existing rows or tables.
- Staff role changes are protected by RLS and the administrator check. Direct client writes to role/verification metadata are revoked. Profile writes are limited to the caller's own profile and editable columns; activity timestamps are server-managed.
- Avatar object insert/update/delete policies are scoped to `avatars/<auth.uid()>/` in the existing bucket. Additional RESTRICTIVE policies constrain older permissive rules for `ilui-assets`: normal users can only write their own avatar folder, administrators can write non-avatar site assets, and anonymous writes to this bucket are denied. The profile trigger validates that a saved avatar URL points to the caller's own folder.
- Added migration `20261221_12_profile_security_audit.sql`. It is read-only: it asserts the expected RLS, grants, role/verification controls, storage policies and SECURITY DEFINER search paths. It raises an exception when an expected control is missing.
- No `service_role` key is included in browser code.

## Verification performed in the build environment

- `node --check` passed for the shared JavaScript assets and all inline HTML scripts.
- CSS parsed with zero top-level syntax errors.
- All local HTML asset references resolve within the project folder.
- ZIP archive integrity is checked after packaging.

## Not verified here

- The migrations have not been executed against the live Supabase project. Migration 12 is a read-only audit to run in that project after migrations 10 (if not previously applied) and 11.
- Browser testing with actual signed-in users and the live Supabase RLS policies has not been performed in this isolated build environment. Do not treat static code checks as a live security certification.
