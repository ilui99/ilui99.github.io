# Limitations and required live checks

- The requested new-user `Database error saving new user` cannot be safely fixed without the actual `auth.users` trigger definitions and Postgres error from the user's Supabase project. This package includes a read-only diagnostic SQL file. Do not disable unknown auth triggers.
- OTP verification requires Supabase Confirm signup email template to contain `{{ .Token }}`, Confirm email to be enabled, correct Site URL/redirect allow list and custom SMTP for arbitrary recipients. The project owner must configure these in Supabase Dashboard.
- The language layer translates known interface strings and dynamically inserted UI strings, but it deliberately does not translate user-authored review text, portfolio titles, descriptions or arbitrary external data. A true editorial translation of every CMS label/content still needs reviewed translations.
- Favicon upload relies on authenticated admin access to `ilui-assets` Storage and write permission to `settings`. If the existing bucket policies reject it, no policy is weakened; the error is shown in the Branding panel.
- Browser automation across all viewport sizes, live Supabase auth, Storage upload and Cloudflare/GitHub deployment are not run from this build environment.
- Search indexing and rankings cannot be guaranteed by metadata alone; submit sitemap and pages to Google Search Console and Bing Webmaster Tools.
