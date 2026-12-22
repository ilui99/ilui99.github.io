# ILUI STUDIO 10.9.8 — Repair 2

- Removed the changing sticky-header top offset from the fixed Telegram button and moved the button to body to avoid transformed header containing blocks.
- Fixed legacy tuple/object shape handling for saved link settings and editor rows; custom links now remain authoritative after contacts load.
- Forced true portrait 9:16 frames for Reels in the home ribbon and work gallery; horizontal cards remain 16:9.
- Stabilized cursor hotspot on press without moving the pointer art away from the click point.
- Enforced avatar preview and cropper hidden states and circular display.
- Expanded English and Belarusian review, profile, request and hero strings.
- Updated every local HTML asset version to repair2; enhancement stylesheet is loaded before first paint.
- No database schema, existing data, or Supabase migrations were modified.

Browser sessions, live Supabase RPC/Storage, and CDN deployment must still be checked on the published site.
