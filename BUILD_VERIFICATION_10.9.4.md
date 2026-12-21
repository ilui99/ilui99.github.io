# ILUI STUDIO 10.9.4 — build verification

## Checked in this build environment
- JavaScript syntax: `assets/ilui-enhancements.js`, `assets/ilui-theme.js`, `assets/ilui-i18n.js` and each executable inline script in `index.html`, `previews.html`, `order.html`, `orders.html`.
- HTML parser checks and duplicate IDs across all four HTML pages.
- Local references used by script, link, img and source elements.
- CSS syntax using tinycss2.
- `site.webmanifest` parses as JSON.
- Favicon family includes 16, 32, 48, 192 and 512 pixel assets plus ICO and Apple touch icon.
- A shared Supabase browser client is reused by the enhancements layer; no service-role key is present in client assets.

## Not verified here
- Real Supabase signup and email delivery, because the project database, trigger definitions, SMTP provider and Auth/Postgres logs are not accessible from this build environment.
- Browser interactions on desktop/mobile devices, profile editing, admin storage upload and responsive visual QA.
- Cloudflare Pages/GitHub Pages deployment and live search indexing.

The signup error `Database error saving new user` remains a database-side investigation until the read-only diagnostic output and matching Postgres log are reviewed. Do not disable the profile guard or drop auth triggers as a workaround.
