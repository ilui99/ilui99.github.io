# ILUI STUDIO 10.9.7 — Restoration hotfix

## Why this repair was needed
The 10.9.6 hotfix archive had a fatal startup problem in `assets/ilui-enhancements.js`: it called `installRibbonMotion()` but that function was missing, and the `init()` routine was also absent. The first call could throw before the initialization routine and its page-reveal `finally` handler ran. This prevented the editor/mode/hand initialization from running and could leave the page behind its boot visibility rule.

## Changes
- Restored `installRibbonMotion()` and `init()` to the enhancements script.
- Made initialization tasks fail independently (`Promise.allSettled`) so a failed optional request does not stop unrelated interface features.
- Fixed the editor permission guard to use the existing `canUseEditorialMode()` check, consistently allowing the authorized AUTHOR, MODERATOR, or admin account when the editorial mode is enabled.
- Preserved the original 10.9.4 `ilui-theme.css` as the Motion Original typography/button baseline. Only narrowly scoped functional styles for role badges, editor links, avatar picker, and the lower-left settings control were retained/appended.
- Removed duplicate prepaint scripts and made the page fail open instead of hiding the whole body while remote initialization runs.
- Restored a clear “Выбрать аватарку” button while retaining the existing Supabase Storage upload and crop flow.
- Deferred database reads triggered by Supabase auth-state events until after the auth callback returns, avoiding work while the auth event lock is held.
- Restored translations for review controls and the split hero heading; user-authored review text remains untranslated.
- Removed the “Для глаз” theme option and normalized its old stored value to the default theme without clearing other preferences.
- Kept the browser-native cursor active to preserve the exact click hotspot; no custom cursor overlay is installed.
- Preserved the existing Supabase project, tables, accounts, reviews, profiles, policies, and stored settings. No SQL migration is included or required.

## Explicitly preserved
- Existing font definitions and Motion Original typography from 10.9.4.
- Existing color themes except the removed “Для глаз” option.
- Existing GOTHIC, PRISM, MONARCH, and NEON PULSE styles.
- Existing authentication, reviews, orders, profiles, storage and editor logic, with the startup and permission fixes described above.
