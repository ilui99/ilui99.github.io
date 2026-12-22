# ILUI STUDIO 10.9.10 — Full Fix Pack

Based on the working 10.9.9.1 project, with the 24×29 px cursor sizing from 10.9.9.2. Motion Original typography and the existing color themes are retained.

## Included fixes

### Reviews, profile and public content
- Enforced circular geometry for review avatars and reaction faces.
- Kept the review-profile dialog above the detached home portfolio ribbon.
- Preserved the existing CLIENT/CRITIC/AUTHOR/MODERATOR role labels and their existing staff controls.
- Kept public review and reply bodies marked for display-only translation.
- Added translation coverage for the common Preview and Order form placeholders, labels, viewer instructions, scoring copy, service descriptions, review controls, rates/currency labels and footer copy.
- Added public-text language detection so English text is not translated from Russian, and Russian/English public text can be translated into the selected English/Belarusian locale.
- Translation is applied only to the visible DOM. Original review, reply, title and description values are not written back to Supabase.

### Portfolio and video formats
- Preserved 9:16 vertical and 16:9 horizontal video cards and thumbnails.
- Fixed the portfolio “Add video” tile to follow the active tab: 9:16 for Vertical and 16:9 for Horizontal.
- Kept the same active-format behavior when the editor dynamically inserts the add tile after the page has loaded.
- Preserved the detached, independently positioned hero ribbon and its resize/move controls.
- Restored the glass treatment and internal horizontal track styling after the ribbon is moved outside the hero stacking/overflow context.

### Cursor and preview viewer
- Kept the smaller 24×29 px SVG cursor.
- Added the missing vertical-text, all-scroll and no-drop SVG states already referenced by cursor state detection.
- Corrected cursor offsets for the smaller arrow and centered states such as text, zoom, resize and help.
- Click feedback scales the SVG only; the cursor hotspot/outer coordinate is not moved.
- System cursors are hidden on supported desktop fine-pointer devices while the custom cursor is active. Text inputs use the custom I-beam glyph.
- Kept viewer help text and keyboard navigation/zoom improvements.

### Themes and pages
- Kept Motion Original and existing color themes. No GOTHIC/PRISM/MONARCH/NEON PULSE style selector is added.
- Retained light-theme contrast overrides.
- Bumped static asset cache tokens to 10.9.10-fullfix.
- Regenerated GitHub Pages clean-route copies at `previews/index.html` and `order/index.html` with root-relative assets.

## Data and migrations
- No tables, accounts, reviews, replies, reactions, orders or stored settings were deleted.
- No new SQL migration is introduced in this pack.
- Migration 17 from the previous release remains in the project. Apply it only if it has not already been successfully applied; never rerun an applied migration.
