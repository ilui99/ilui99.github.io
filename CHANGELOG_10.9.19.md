# ILUI STUDIO 10.9.19

- Kept the 10.9.18 stable base and preserved the existing authentication/Supabase setup.
- Expanded the visual editor: rich text changes, image/background replacement on any selected element, and custom PNG/JPG/WEBP/GIF/SVG assets on the page.
- Saved custom assets with editor layout settings and reapplied edits to dynamically inserted page content.
- Added persistent Particle Trail, 3D Tilt, Magnetic Cursor, Spotlight Cursor, Dynamic Glow and Parallax Mouse controls.
- Reworked pointer effects to use individual CSS transforms/overlay layers so they do not overwrite saved element transforms or background images.
- Improved animation engine binding for content loaded after the initial page render.
- Fixed CLIENT / CRITIC / VISITOR nickname styling.
- Removed the custom cursor click scaling/offset and synchronized its hotspot on pointer down.
- Updated page cache-busting versions across the site.

Authentication and Supabase integration were not intentionally modified.
