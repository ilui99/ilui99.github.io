# ILUI 10.9.1 — Supabase security audit notes (Stage 9)

## Scope

This is a source-code and migration review of the ILUI project files. It is not a query of the live Supabase catalog and does not certify the deployed database until the SQL migrations are applied and the read-only audit script completes successfully.

## Client bundle review

- The browser bundle uses the public Supabase publishable/anon key only.
- No `service_role` credential is present in the client source.
- Profile roles and verification are not written directly from the browser. The client calls `ilui_set_profile_role` and `ilui_set_profile_verified`; both functions validate the caller on the database side.
- Profile activity is updated only by `ilui_touch_profile_activity`; the profile write trigger rejects client-supplied activity timestamps.
- Avatar upload path is constructed as `avatars/<authenticated-user-id>/<generated-file>.webp`; the server-side Storage policies in migration 11 scope avatar object mutations to the same owner folder.

## Database controls introduced/required

| Area | Database control |
|---|---|
| Reviews | Owner-only insert/update; owner or moderator/admin delete; trigger locks owner/category/created timestamp and owns edit metadata. |
| Replies | Owner-only insert/update; trigger validates review/parent relationship and server-derived mention target. |
| Reactions | No direct client mutation policies; atomic authenticated RPC enforces one reaction per user/review and toggle behavior. |
| Staff roles | Self-read plus administrator-only management; direct anonymous write privileges removed. |
| Profile roles | Public read, no direct client write; administrator-only RPC for AUTHOR/MODERATOR. |
| Verification | Public read, no direct client write; AUTHOR-only RPC grant/revoke. |
| Profiles | Public read; own-profile insert/update only; editable columns are explicitly granted; `id` and activity timestamp are server protected. |
| Activity | Server timestamp is rate-limited to a five-minute interval. |
| Avatar storage | Existing public-read bucket retained; authenticated object mutations restricted to `avatars/<auth.uid()>/`. |

## Migrations and order

1. `20261221_10_reviews_replies_reactions.sql` — Stage 7 review/reply/reaction schema and policies. Run only if it has not already completed successfully in the live project. Do not rerun merely because a new website ZIP is deployed.
2. `20261221_11_profiles_roles_verification.sql` — Stage 8 profiles/roles/verification and Stage 9 hardening. Run once after migration 10. It has preflight checks and aborts rather than replacing a missing core table or the existing Storage bucket.
3. `20261221_12_profile_security_audit.sql` — read-only assertions. Run after migration 11. It performs no data/table/policy/grant mutation and raises an exception if an expected control is missing.

## Limitations / live checks still required

- The live Supabase policies, grants, table definitions, bucket configuration and deployed functions were not queryable from this build session. Migration 11 therefore checks required table/column/bucket preconditions at execution time; migration 12 checks important resulting policies and privileges.
- Existing unlisted permissive Storage policies or project-specific policies cannot be conclusively ruled out by static source inspection. Review the live `pg_policies` rows for `storage.objects`, `public.staff`, and `public.profiles` if the audit raises an exception or if this project has custom Storage workflows.
- A successful SQL Editor execution of migration 11 and a successful migration 12 audit are required before relying on role, verification, profile and avatar security.
- Test with at least two ordinary accounts plus one administrator and one AUTHOR account: one account must fail to edit another's review/reply/profile; a non-admin must fail to assign roles; a non-AUTHOR must fail to grant verification; and users must fail to upload/replace avatar objects outside their own folder.

## Data preservation

The migrations add fields/tables/indexes and replace selected RLS policies/grants. They do not drop review/profile/staff data or existing core tables. Migration 10 only removes the old unique constraint/index on `(kind, user_id)` so a user can leave multiple reviews in a category, and creates the new reply/reaction tables. Always retain a project backup before applying SQL.

## Anonymous RPC grant hotfix

If the privilege audit reports that `anon` can execute a protected profile/activity/reaction RPC, run `supabase/migrations/20261221_11a_fix_anon_rpc_grants.sql` after migration 11 and before rerunning the read-only audit. It explicitly revokes any legacy direct grants from `anon` as well as `PUBLIC`, then restores `EXECUTE` only to `authenticated` and verifies both sides. It does not change table rows, RLS, Storage policies, or user data.
