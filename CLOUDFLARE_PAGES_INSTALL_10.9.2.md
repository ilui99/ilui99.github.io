# Установка ILUI STUDIO 10.9.2 на Cloudflare Pages

## Публикация через GitHub
1. Сделай резервную копию текущего репозитория.
2. Распакуй ZIP так, чтобы `index.html`, `previews.html`, `order.html`, `assets/`, `_headers` и `_redirects` оказались непосредственно в корне репозитория.
3. Не удаляй `.git`.
4. В GitHub Desktop проверь список изменённых файлов, сделай Commit и нажми Push origin.
5. В Cloudflare Dashboard открой Workers & Pages → свой Pages project → Deployments и дождись успешного deployment.

## Настройки build
- Framework preset: `None`.
- Build command: оставить пустым.
- Build output directory: `/` (корень проекта; если интерфейс Cloudflare требует относительный путь, оставь `.`).
- Root directory: пусто/корень репозитория.

`_headers` и `_redirects` должны находиться в корне публикуемого output directory. После деплоя проверь `/`, `/previews` и `/order` на desktop и телефоне. HTML задан `no-cache`; у статических assets query version изменён.

## Важное
Не добавляй `SUPABASE_SERVICE_ROLE_KEY` в Cloudflare Pages variables для статического frontend. В клиентском коде используется только publishable/anon key, а безопасность данных обеспечивается RLS/RPC. Если в будущем появится серверная функция, секреты можно хранить только в её server-side environment.
