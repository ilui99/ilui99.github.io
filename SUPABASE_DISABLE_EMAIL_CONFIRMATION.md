# Отключение подтверждения почты в Supabase

В Supabase Dashboard открой проект → Authentication → Sign In / Providers → Email → выключи Confirm email. В некоторых вариантах панели Email находится в Authentication → Providers. Сохрани настройки.

После выключения Confirm email метод `supabase.auth.signUp()` должен возвращать и пользователя, и сессию. Email Templates и SMTP для этого сценария не нужны. Это отключает доказательство владения почтовым ящиком: DNS-проверка на сайте проверяет только домен.

Применить один раз миграцию `supabase/migrations/20261222_14_signup_without_email_confirmation.sql` после уже использованных миграций профиля. Не запускай миграции 10–13 повторно.
