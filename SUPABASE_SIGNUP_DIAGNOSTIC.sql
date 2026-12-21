-- Read-only diagnostic for "Database error saving new user".
-- Run in Supabase SQL Editor. This script does not modify data or permissions.

-- 1) All triggers attached to auth.users and the exact trigger function body.
select t.tgname as trigger_name,
       pg_get_triggerdef(t.oid, true) as trigger_definition,
       p.proname as function_name,
       pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer,
       p.proconfig as function_settings,
       pg_get_functiondef(p.oid) as function_definition
from pg_trigger t
join pg_class c on c.oid=t.tgrelid
join pg_namespace n on n.oid=c.relnamespace
join pg_proc p on p.oid=t.tgfoid
where n.nspname='auth' and c.relname='users' and not t.tgisinternal
order by t.tgname;

-- 2) Profile columns, defaults and nullability.
select column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema='public' and table_name='profiles'
order by ordinal_position;

-- 3) Profile constraints.
select con.conname, con.contype, pg_get_constraintdef(con.oid, true) as definition
from pg_constraint con
where con.conrelid='public.profiles'::regclass
order by con.conname;

-- 4) Profile triggers and their functions.
select t.tgname as trigger_name, pg_get_triggerdef(t.oid, true) as trigger_definition,
       p.proname as function_name, pg_get_userbyid(p.proowner) as function_owner,
       p.prosecdef as security_definer, p.proconfig as function_settings,
       pg_get_functiondef(p.oid) as function_definition
from pg_trigger t
join pg_proc p on p.oid=t.tgfoid
where t.tgrelid='public.profiles'::regclass and not t.tgisinternal
order by t.tgname;

-- 5) Last auth-related database errors must be checked separately in Dashboard:
-- Logs -> Postgres Logs and Authentication Logs, filtered to the failed signup timestamp.
