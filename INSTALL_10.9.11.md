# Установка ILUI STUDIO 10.9.11

1. Сделайте резервную копию текущей папки сайта.
2. Замените файлы сайта содержимым архива 10.9.11, сохранив структуру корня.
3. В Supabase → SQL Editor выполните `supabase/migrations/20261222_18_moderator_scoped_permissions.sql`. Миграции 10–17 повторно не запускайте.
4. Разверните Edge Function: `supabase functions deploy admin-user-management`. Исходник находится в `supabase/functions/admin-user-management/index.ts`.
5. После публикации откройте сайт с жёстким обновлением (Ctrl+F5).

Модератору для управления портфолио и блокировок нужно включить MODERATOR MODE. Визуальный редактор и управление сайтом остаются только у AUTHOR.
