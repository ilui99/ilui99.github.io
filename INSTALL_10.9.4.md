# Installation — Ilui Studio 10.9.4

1. Back up the current site folder/repository.
2. Extract this ZIP directly into the repository root; merge/replace files and keep `.git` intact.
3. Commit and push the update through GitHub Desktop, or deploy the repository root to Cloudflare Pages.
4. Hard-refresh the site after deployment.
5. In the visual admin dashboard, open **Брендинг и SEO** to upload a 512x512 square PNG/ICO favicon and an Open Graph preview image. This requires the existing `ilui-assets` bucket write policy for site admins and write access to the `settings` table. Policies were not weakened.
6. Select a language and global visual style in the home-page settings. The choice is stored in same-origin localStorage and applies across pages on that origin.

## Email OTP configuration
See `SUPABASE_EMAIL_OTP_SETUP.md`. The Supabase Confirm signup email template must include `{{ .Token }}`, Confirm email must be enabled, redirect URLs must include the site's URL, and production signup should use custom SMTP.

## Signup database error
Run `SUPABASE_SIGNUP_DIAGNOSTIC.sql` as a read-only diagnostic. Correlate a failed registration attempt with Supabase Authentication Logs and Postgres Logs. The database-side trigger cannot be safely rewritten without its live definition and exact error.

No SQL migration is included in this release. Existing migration files are retained for reference only; do not re-run migrations that have already been applied.
