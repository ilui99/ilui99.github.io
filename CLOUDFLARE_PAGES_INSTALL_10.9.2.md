# Установка ILUI 10.9.2 на Cloudflare Pages

## Вариант A — GitHub подключён к Cloudflare Pages

1. Сделай резервную копию текущей папки репозитория.
2. Распакуй `ILUI-10.9.2-final.zip` и скопируй **всё содержимое архива прямо в корень репозитория**. Не создавай дополнительную папку вокруг `index.html`. Не удаляй `.git`.
3. Проверь, что в корне рядом находятся `index.html`, `previews.html`, `order.html`, `orders.html`, `_headers`, `_redirects`, `assets/` и `supabase/`.
4. Открой GitHub Desktop, сделай Commit и Push origin.
5. В Cloudflare Dashboard открой Workers & Pages → Pages → свой проект → Deployments. Дождись статуса Success.
6. Для Git-интеграции параметры статического проекта:
   - Framework preset: `None`.
   - Build command: оставить пустым (сборщик не требуется).
   - Build output directory: `.` (корень репозитория).
   - Root directory: пусто, если HTML лежит в корне.
7. Открой домен Cloudflare Pages и проверь `/`, `/previews`, `/order`.

## Вариант B — Direct Upload

1. Распакуй ZIP локально.
2. При Direct Upload выбери папку с файлами проекта (внутри неё должен сразу находиться `index.html`, а не ещё одна папка проекта).
3. Размести папку как новый deployment существующего Pages-проекта.

## Проверка публикации

- В Cloudflare Pages deployment статус должен быть `Success`.
- Открой `/previews` и `/order` в приватном окне или с жёсткой перезагрузкой `Ctrl+Shift+R`.
- В DevTools → Network проверь, что HTML отвечает с `Cache-Control: no-cache, no-store, must-revalidate`, а файлы `/assets/*` — с долгим cache-control.
- Убедись, что `_headers` и `_redirects` находятся на верхнем уровне output directory.

## Если до сих пор GitHub Pages

Файлы `_headers` и `_redirects` не управляют HTTP-заголовками GitHub Pages. Для чистых маршрутов и контроля cache headers используй Cloudflare Pages deployment, либо отдельно настрой соответствующий CDN/хостинг. Само добавление `_headers` в GitHub-репозиторий не заставляет GitHub Pages применять эти директивы.

## Supabase

После публикации отдельно выполни инструкции из `SUPABASE_MIGRATIONS_10.9.2.md`. Публикация статических файлов сама по себе SQL не запускает.
