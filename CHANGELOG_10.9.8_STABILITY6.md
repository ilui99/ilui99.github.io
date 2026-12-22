# ILUI STUDIO 10.9.8 — Stability Fix Pack 6

## Fixed in this patch
- Native GitHub Pages clean routes: `previews/index.html` and `order/index.html`; their assets use absolute `/assets/...` paths. Main navigation now points to `/previews/` and `/order/`.
- Updated asset version query tokens across the current runtime files to prevent reuse of previously cached CSS/JS.
- Kept public content visible immediately; Supabase refresh runs independently from first paint.
- Enforced separate 9:16 vertical and 16:9 horizontal aspect ratios in both the hero ribbon miniatures and portfolio grid; type normalization reads kind/type/format/orientation.
- Kept Telegram fixed to the viewport during scroll and clear stale URL if the saved Telegram link is removed.
- Link editor applies new links optimistically, writes to the existing `settings` row (`key='site'`), verifies the server read-back, and rolls back locally with a visible error if RLS rejects the write.
- Avatar image crop is pointer-drag based with wheel and +/- scaling; visible slider controls remain hidden. Improved status/contrast and profile save alignment.
- CLIENT/CRITIC request UI now gives an explicit result/error and points to migration 15 if the RPC is missing.
- Re-enabled a single custom SVG cursor with a stable fixed-coordinate hotspot; it has no pointer hit-testing, and text fields retain text cursor.
- Preserved Motion Original typography and the existing color themes. No GOTHIC/PRISM/MONARCH/NEON PULSE selector is present in this build.
- Portfolio ribbon move/resize uses inline `!important` geometry so legacy CSS cannot override its x/y/width/height.

## Not changed
- No existing Supabase tables, accounts, reviews, orders, or stored settings were deleted.
- No SQL migrations are included in this patch.

## Hosting note
GitHub Pages ignores Cloudflare `_redirects` and `_headers`. The folder-based `previews/` and `order/` routes are included so these clean URLs work natively on GitHub Pages.
