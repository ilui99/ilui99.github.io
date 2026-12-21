# Ilui Studio 10.9.4

This update adds shared language/visual-style preferences, an admin branding and SEO panel, dynamic title/description/Open Graph/favicon metadata, sitemap/robots/manifest files, a gradient arrow cursor, hero ribbon resizing and 9:16 hero thumbnails, and a signup email OTP UI flow.

- Russian remains the source language.
- English and Belarusian dictionaries cover common interface labels; user-authored content is intentionally not translated.
- Admin favicon upload uses the existing `ilui-assets` Storage bucket and writes metadata to the existing `settings` table (`key = site_branding`).
- No schema migration is included.
- Signup flow expects Supabase OTP email configuration. It cannot repair an `auth.users` database trigger failure; use the read-only diagnostic and review live logs before changing database functions.
