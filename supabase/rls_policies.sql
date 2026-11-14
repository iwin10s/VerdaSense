-- VerdaSense: Row Level Security and storage policies.
-- DRAFT, NOT APPLIED. Run supabase/rls_preflight.sql first (read-only). Then
-- review this file and run it section by section in the Supabase
-- SQL editor. Every statement is idempotent (drop ... if exists / create).
--
-- Tables and columns are inferred from the app code (packages/*_repository
-- and supabase/functions); the repo has no schema dump. Run section 0 first
-- and check its output against the assumptions noted below.
--
-- Owner rule: a signed-in user can only reach rows / files that belong to
-- auth.uid(). Comparisons cast both sides to text, so they work whether
-- user_id is uuid or text (section 0 shows which; tables here are small, so
-- the lost index use doesn't matter).
--
-- The app never needs anon (signed-out) access to any table or file, so no
-- policy grants anything to anon.

------------------------------------------------------------------------------
-- 0. PREFLIGHT (read-only). Run and keep the output.
------------------------------------------------------------------------------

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

------------------------------------------------------------------------------
-- 1. ENABLE RLS on every app table.
--    Once enabled, a table with no policy for a role denies that role
--    everything. The service role (edge functions, dashboard) bypasses RLS.
------------------------------------------------------------------------------

alter table public.users             enable row level security;
alter table public.wounds            enable row level security;
alter table public.wound_comparisons enable row level security;
alter table public.appointments      enable row level security;

------------------------------------------------------------------------------
-- 2. TABLE POLICIES
------------------------------------------------------------------------------

-- 2a. users: one profile row per account, key user_id.
--     App: select (eq user_id), upsert on sign-up and profile edits.
--     upsert needs insert + update (+ select to return the row).
--     No delete in the app.
drop policy if exists "users: read own"   on public.users;
drop policy if exists "users: insert own" on public.users;
drop policy if exists "users: update own" on public.users;

create policy "users: read own" on public.users
  for select to authenticated
  using (user_id::text = (select auth.uid())::text);

create policy "users: insert own" on public.users
  for insert to authenticated
  with check (user_id::text = (select auth.uid())::text);

create policy "users: update own" on public.users
  for update to authenticated
  using (user_id::text = (select auth.uid())::text)
  with check (user_id::text = (select auth.uid())::text);

-- 2b. wounds: one row per check.
--     App: insert (saveWoundWithResults), select + realtime stream
--     (getWounds, getWoundsByImageNames, getWoundCategories).
--     No update or delete today (updateBoundingBoxes / deleteWound are
--     unimplemented), so none is granted. Add them when those features land.
drop policy if exists "wounds: read own"   on public.wounds;
drop policy if exists "wounds: insert own" on public.wounds;

create policy "wounds: read own" on public.wounds
  for select to authenticated
  using (user_id::text = (select auth.uid())::text);

create policy "wounds: insert own" on public.wounds
  for insert to authenticated
  with check (user_id::text = (select auth.uid())::text);

-- 2c. wound_comparisons.
--     App: insert ... select().single() (saveComparison), select + stream
--     (getComparisons). No update or delete.
drop policy if exists "wound_comparisons: read own"   on public.wound_comparisons;
drop policy if exists "wound_comparisons: insert own" on public.wound_comparisons;

create policy "wound_comparisons: read own" on public.wound_comparisons
  for select to authenticated
  using (user_id::text = (select auth.uid())::text);

create policy "wound_comparisons: insert own" on public.wound_comparisons
  for insert to authenticated
  with check (user_id::text = (select auth.uid())::text);

-- 2d. appointments.
--     App: select + stream (getAppointments); update status = 'cancelled'
--     by id (cancelAppointment). Inserts come ONLY from the book-slot edge
--     function with the service role, which bypasses RLS, so users get no
--     insert policy (they can't create appointments that skip the calendar).
--     Users may only change status, and only to 'cancelled'.
drop policy if exists "appointments: read own"   on public.appointments;
drop policy if exists "appointments: cancel own" on public.appointments;

create policy "appointments: read own" on public.appointments
  for select to authenticated
  using (user_id::text = (select auth.uid())::text);

create policy "appointments: cancel own" on public.appointments
  for update to authenticated
  using (user_id::text = (select auth.uid())::text)
  with check (
    user_id::text = (select auth.uid())::text
    and status = 'cancelled'
  );

-- Column-level: signed-in users can update the status column only
-- (not date, time, user_id, meet_link, google_event_id...).
revoke update on public.appointments from anon, authenticated;
grant  update (status) on public.appointments to authenticated;

------------------------------------------------------------------------------
-- 3. STORAGE
--    Buckets: wound-images, profile-picture. Every app path starts with the
--    owner's id:
--      wound-images/{uid}/original_wound/{name}
--      wound-images/{uid}/overlay_wound/{name}_overlay.webp
--      wound-images/{uid}/segmentation_mask/{name}_mask.webp
--      wound-images/{uid}/tissue_classification/{name}_tissue.webp
--      wound-images/{uid}/overlay_mask/{a}_{b}_{ts}_overlay_mask.png
--      profile-picture/{uid}/profile_{uid}.{ext}
--    The app only uses createSignedUrl (never getPublicUrl), so private
--    buckets need no app change. createSignedUrl needs SELECT;
--    upload(upsert: true) needs INSERT + SELECT + UPDATE. No deletes in app.
------------------------------------------------------------------------------

-- 3a. Remove the existing permissive policies found in 0f.
--     FILL IN the names from 0f, e.g.:
-- drop policy if exists "<name from 0f>" on storage.objects;

-- 3b. Make both buckets private.
update storage.buckets set public = false
where id in ('wound-images', 'profile-picture');

-- 3c. Own-folder policies.
drop policy if exists "app files: read own folder"   on storage.objects;
drop policy if exists "app files: upload own folder" on storage.objects;
drop policy if exists "app files: update own folder" on storage.objects;

create policy "app files: read own folder" on storage.objects
  for select to authenticated
  using (
    bucket_id in ('wound-images', 'profile-picture')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "app files: upload own folder" on storage.objects
  for insert to authenticated
  with check (
    bucket_id in ('wound-images', 'profile-picture')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "app files: update own folder" on storage.objects
  for update to authenticated
  using (
    bucket_id in ('wound-images', 'profile-picture')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id in ('wound-images', 'profile-picture')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

------------------------------------------------------------------------------
-- 4. SHARED DATA
--    None. Appointment slots come from Google Calendar through the get-slots
--    edge function, and clinic search uses the Google Places API from the
--    app. There is no clinics or slots table, so no shared read-only policy
--    is needed. If section 0c lists other tables, decide on each before
--    enabling RLS on it.
------------------------------------------------------------------------------

------------------------------------------------------------------------------
-- 5. SIGN-UP TRIGGER (email confirmation is ON)
--    With confirmation on, auth.signUp returns no session, so the app can't
--    write its own users row: RLS (section 2a) rejects anon writes. The
--    server creates the row instead, when the account is created.
--    The app already sends the name as signUp metadata
--    (supabase_users_repo.dart: signUp(..., data: {'name': ...})), which
--    lands in auth.users.raw_user_meta_data ->> 'name'.
--    Signing up again with an existing email (confirmation on) creates no
--    auth.users row, so the trigger doesn't fire and nothing is overwritten.
--    Check 0b / 0b2 first: users.user_id must be unique, and every other
--    NOT NULL column without a default must be filled here.
------------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.users (user_id, email, name)
  values (
    new.id,
    new.email,
    coalesce(nullif(trim(new.raw_user_meta_data ->> 'name'), ''), '')
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

-- Only the trigger should run it.
revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 5b. OPTIONAL backfill, if 0i shows accounts without a profile row.
-- insert into public.users (user_id, email, name)
-- select u.id, u.email, coalesce(nullif(trim(u.raw_user_meta_data ->> 'name'), ''), '')
-- from auth.users u
-- where not exists (select 1 from public.users p where p.user_id::text = u.id::text)
-- on conflict (user_id) do nothing;

------------------------------------------------------------------------------
-- 6. ROLLBACK (if the app breaks after applying). Disabling RLS restores
--    today's behaviour immediately; the policies can stay in place.
------------------------------------------------------------------------------

-- drop trigger if exists on_auth_user_created on auth.users;
-- drop function if exists public.handle_new_user();
-- alter table public.users             disable row level security;
-- alter table public.wounds            disable row level security;
-- alter table public.wound_comparisons disable row level security;
-- alter table public.appointments      disable row level security;
-- grant update on public.appointments to authenticated;
-- update storage.buckets set public = <value from 0e> where id = '...';
-- (and recreate the storage policies dropped in 3a, from the 0f output)
