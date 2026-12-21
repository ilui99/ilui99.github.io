# Ilui Studio 10.9.4 — account, i18n, visual styles and branding

- Added Russian / English / Belarusian language selector and shared persistent translation layer for interface text. User-created portfolio titles and review bodies are left unchanged.
- Added global visual styles: GOTHIC, PRISM, MONARCH and NEON PULSE. They are stored locally and apply across all pages on the same origin.
- Added admin dashboard Branding & SEO panel: title, description, search phrases, favicon upload and Open Graph image upload. Metadata is saved in the existing `settings` table; favicon and social image use the existing `ilui-assets` Storage bucket.
- Updated static SEO metadata, canonical URLs, Open Graph and JSON-LD; added `robots.txt`, `sitemap.xml` and `site.webmanifest`.
- Reworked signup into email/password creation followed by an OTP verification screen when Supabase requires email confirmation. Added resend-code flow and clearer handling of database trigger errors.
- Refined portfolio ribbon stacking, resize support and 9:16 miniatures in the hero carousel.
- Replaced the custom razor/blade cursor with a small gradient arrow and animated sparkles; native click targets are not intercepted and touch devices retain the system cursor.
- Added responsive theme/style controls and more accessible auth code input.

## Data compatibility
No existing reviews, profiles, works, services or roles are deleted. Branding is stored as `settings.key = site_branding`. No SQL migration is included because the new client settings use the existing settings table and storage bucket.
