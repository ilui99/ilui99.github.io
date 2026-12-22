# Installation — ILUI STUDIO 10.9.7

1. Keep a backup of the current repository folder.
2. Extract the ZIP contents directly into the root of the existing GitHub repository.
3. Replace matching files. Do not delete or replace the `.git` directory.
4. In GitHub Desktop, inspect the changed files, commit, then Push origin.
5. After GitHub Pages publishes the commit, open the site with Ctrl+F5.

No Supabase SQL migration is required. Do not rerun earlier migrations. The package does not clear localStorage or Supabase auth storage and does not sign the user out.

If the browser still shows the account as signed out after publication, use the normal “Войти” button once. The account and password are stored by Supabase and are not changed by this file update.
