# ILUI STUDIO 10.9.6 — hotfix 1: verification report

## Confirmed from source
- The original `index.html` calls `renderLinks()` before the later `const esc = ...` declaration. This is a temporal-dead-zone error and aborts the remainder of the containing inline script.
- The main page still contains the reviews section (`#reviews`).
- The login button (`#auBtn`) handler, Supabase client setup, review initialization and settings button insertion are later in the same inline script, so they were skipped after the exception.
- The source does not clear local storage or call `signOut()` during startup. The explicit sign-out call is attached to the user's logout button.

## Applied hotfix
- Moved `esc()` and `safeUrl()` before `renderLinks()`.
- Added a local try/catch around `renderLinks()` as a guard against unrelated link-rendering errors aborting site startup.
- Updated CSS/JS/favicon resource query strings to `10.9.6-hotfix1` to avoid reusing the old asset URLs.
- Disabled the unstable custom cursor overlay; native cursor is restored for precise pointer position and clicks.
- Added a CSS override that keeps the settings button visible at the lower-left of the page.
- Kept existing reviews, auth, profiles, editor and Supabase code; no data or SQL schema is changed.

## Static checks performed
- `node --check` passed for all inline scripts in `index.html`, `previews.html`, `order.html`, `orders.html` and all local `.js` files in `assets/`.
- CSS parsing completed with zero parse errors.
- HTML parsing found no duplicate IDs in the four HTML documents.
- Direct local resource paths were reviewed; templated runtime URLs and route aliases are not static file paths.
- The helper declaration now precedes the first `renderLinks()` call.
- ZIP integrity check passed.

## Not verified in this environment
- Actual sign-in/session restoration against the live Supabase project.
- Live review queries, reactions, and profile actions.
- Full visual behavior in the user's browser and on the deployed GitHub Pages site.

No Supabase migration is included or required for this client-side startup fix.
