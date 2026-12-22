# ILUI STUDIO 10.9.6 — hotfix 1

## Critical root cause
The homepage inline script called `renderLinks()` before the `esc` helper was initialized. In the original archive, `esc` was a lexical `const` declared later in the same script. This caused a temporal-dead-zone `ReferenceError` and stopped the rest of the homepage script. As a result, the Supabase client was not created, the login handler was not attached, review loading did not start, and the settings button was not inserted.

## Fixes
- Moved the shared `esc` and `safeUrl` helpers above the first use in `renderLinks()`.
- Removed the later duplicate helper declaration.
- Wrapped link rendering in a local error boundary so a future link-rendering problem cannot abort the rest of the homepage initialization.
- Bumped static resource query versions to `10.9.6-hotfix1` to avoid serving the previous CSS/JS from cache.
- Disabled the unstable custom cursor overlay and restored the native browser cursor. This is intentional: it preserves exact click coordinates until a custom cursor can be tested properly.
- Forced the settings control to remain visible at the lower-left corner.
- Kept the existing reviews markup and Supabase review-loading code; they were not deleted from the project.

## Session safety
- This hotfix does not call `signOut()`, clear local storage, remove the Supabase auth token, or change account data.
- The main page recreates the shared Supabase client with `persistSession: true` and calls `auth.getSession()`. A still-valid stored session should therefore be restored.
- If the stored session expired or was cleared independently, the user may need to sign in once. The account and password are not modified by this hotfix.

## Validation performed
- JavaScript syntax checks were run for all inline scripts and local JavaScript files.
- HTML structure, duplicate IDs, local asset references, and ZIP integrity were checked.
- The source order was inspected to confirm that `esc` is initialized before `renderLinks()` and that the script continues to the Supabase setup, login handler, settings insertion, and review initialization.
- A live browser session, real Supabase login, persisted-session restoration, and live review queries could not be tested in this environment. These must be confirmed on the published site.
