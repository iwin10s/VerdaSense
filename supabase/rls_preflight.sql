-- VerdaSense RLS preflight. READ-ONLY: selects only. Run in the Supabase SQL editor
-- one query at a time (the editor shows only the last result) and send me each output.

-- 0a. RLS status of every public table (expect rowsecurity = false today).
select schemaname, tablename, rowsecurity
from pg_tables
where schemaname = 'public'
order by tablename;

-- 0b. Every column of the four tables (types, nullability, defaults).
--     Needed to confirm user_id's type and that the sign-up trigger
--     (section 5) can insert a users row with only user_id, email, name.
select table_name, column_name, data_type, is_nullable, column_default
from information_schema.columns
where table_schema = 'public'
  and table_name in ('users', 'wounds', 'wound_comparisons', 'appointments')
order by table_name, ordinal_position;

-- 0b2. Primary key / unique constraints (the trigger's on conflict needs a
--      unique constraint on users.user_id).
select tc.table_name, tc.constraint_type, kcu.column_name
from information_schema.table_constraints tc
join information_schema.key_column_usage kcu
  on tc.constraint_name = kcu.constraint_name and tc.table_schema = kcu.table_schema
where tc.table_schema = 'public'
  and tc.table_name in ('users', 'wounds', 'wound_comparisons', 'appointments')
  and tc.constraint_type in ('PRIMARY KEY', 'UNIQUE')
order by tc.table_name;

-- 0c. Any table the app might use that this file doesn't cover.
--     Anything listed here besides the four tables needs a decision.
select tablename from pg_tables
where schemaname = 'public'
  and tablename not in ('users', 'wounds', 'wound_comparisons', 'appointments');

-- 0d. Existing table policies (expect none).
select schemaname, tablename, policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public';

-- 0e. Buckets: are they public? (A public bucket serves files at
--     /storage/v1/object/public/... to anyone, ignoring every policy.)
select id, name, public from storage.buckets order by id;

-- 0f. Existing storage policies. Uploads work today, so there are probably
--     permissive ones (e.g. "allow all" for anon or authenticated).
--     Copy their names into section 3a before running section 3.
select policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'storage' and tablename = 'objects';

-- 0g. Tables in the realtime publication (the app streams wounds,
--     wound_comparisons and appointments; realtime applies RLS).
select * from pg_publication_tables where pubname = 'supabase_realtime';

-- 0h. Existing triggers on auth.users (expect none; section 5 adds one).
select tgname, pg_get_triggerdef(t.oid)
from pg_trigger t
where t.tgrelid = 'auth.users'::regclass and not t.tgisinternal;

-- 0i. Accounts with no profile row, and unconfirmed accounts.
select
  count(*) filter (where p.user_id is null)        as auth_users_without_profile,
  count(*) filter (where u.email_confirmed_at is null) as unconfirmed_accounts,
  count(*)                                          as auth_users_total
from auth.users u
left join public.users p on p.user_id::text = u.id::text;

-- 0j. Profile rows whose user_id matches no account (orphans).
select count(*) as orphan_profiles
from public.users p
where not exists (select 1 from auth.users u where u.id::text = p.user_id::text);


-- 0k. Rows with no owner. Under RLS these become invisible to every app
--     user (only the dashboard / service role still sees them).
select 'wounds' as table_name, count(*) filter (where user_id is null) as null_user_id, count(*) as total from public.wounds
union all
select 'wound_comparisons', count(*) filter (where user_id is null), count(*) from public.wound_comparisons
union all
select 'appointments', count(*) filter (where user_id is null), count(*) from public.appointments;

-- 0l. Profile photos stored as full URLs instead of storage paths. A stored
--     public URL stops working once the profile-picture bucket is private
--     (the app only signs values that don't start with "http").
select
  count(*) filter (where profile_image_url like 'http%/profile-picture/%') as stored_bucket_urls,
  count(*) filter (where profile_image_url like 'http%'
                   and profile_image_url not like '%/profile-picture/%')    as stored_external_urls,
  count(*) filter (where profile_image_url is not null
                   and profile_image_url not like 'http%')                  as stored_paths
from public.users;
