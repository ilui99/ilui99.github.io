# ILUI STUDIO 10.9.10 — limitations

- Public user-generated content translation uses an external machine-translation endpoint. It is best-effort, can be delayed, may be limited by the provider and can occasionally translate slang or uncommon names imperfectly. Original stored text is not changed. Only explicitly marked public content is eligible.
- Text inside cross-origin embedded players/iframes cannot be translated or have its internal cursor changed by the parent page.
- The custom cursor is intended for desktop devices with a fine pointer. Touchscreens keep native touch interaction.
- This environment cannot confirm the live Supabase account's permissions, current RLS policies, Storage state or production video data.
- CSS/HTML/JavaScript were statically checked; final visual judgement and interactive QA must be done on the published website.
