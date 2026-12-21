# Установка ILUI STUDIO 10.9.5

1. Сделай резервную копию сайта.
2. Замени файлы из ZIP в корне репозитория, сохрани `.git`.
3. В GitHub Desktop выполни Commit и Push origin.
4. В Supabase Dashboard открой Authentication → Sign In / Providers → Email и выключи Confirm email. SMTP и Email Templates для этого режима не нужны.
5. В Supabase SQL Editor один раз выполни `supabase/migrations/20261222_14_signup_without_email_confirmation.sql`. Старые миграции 10–13 повторно не запускай.
6. После публикации открой сайт через Ctrl+F5 и проверь регистрацию новым адресом.

Если `signUp` возвращает `user`, но не `session`, Confirm email ещё включён или изменение настройки не сохранено.
