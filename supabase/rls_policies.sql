-- VerdaSense: Row Level Security, storage policies and sign-up trigger.
-- NOT APPLIED YET.
--
-- Before running:
--   1. supabase/rls_preflight.sql has been run (all outputs reviewed
--      14 Nov 2026).
--   2. The app build from fix/rls (setUserData guard + sign-up fix) is the
--      one in use.
--   3. The edge functions from fix/rls are deployed.
--
-- Run part A, check it succeeded, then run part B. Each part is one
-- transaction: if any statement fails, the whole part is rolled back and
-- nothing changes. Part C is the rollback, commented out. Part D (later)
-- makes cancel-slot the only way to cancel.
--
-- Owner rule: a signed-in user reaches only rows / files whose owner is
-- auth.uid(). Every owner column (users/wounds/wound_comparisons/
-- appointments.user_id) is uuid (0b), so tables compare user_id to
-- auth.uid() directly; storage compares the first path folder as text.
-- No policy grants anything to anon.
--
-- Preflight facts this file relies on:
--   0a  RLS already on for appointments; off for users, wounds,
--       wound_comparisons.
--   0b  every user_id is uuid. users: only user_id and email are NOT NULL
--       (name is nullable, but the app parses it as a non-null String, so
--       the trigger writes '' when the metadata has no name).
--       wounds.user_id and appointments.user_id are nullable.
--   0b2 users: PK user_id, UNIQUE email. wounds, wound_comparisons,
--       appointments: PK id.
--   0c  no other public tables.
--   0d  appointments has 4 policies (select/insert/update/delete own),
--       replaced below.
--   0e  profile-picture is PUBLIC, wound-images is private.
--   0f  9 storage policies, all replaced below.
--   0g  no tables in the realtime publication (unchanged here).
--   0h  no triggers on auth.users.
--   0i  2 of 9 accounts have no profile row (backfilled below).
--   0j  no orphan profile rows.
--   0k  no rows with a NULL user_id (wounds 88, wound_comparisons 18,
--       appointments 14), so no row becomes invisible under RLS.
--   0l  1 stored profile photo, saved as a storage path (no stored URLs),
--       so making profile-picture private needs no data change.

------------------------------------------------------------------------------
-- PART A: tables and sign-up trigger (one transaction)
------------------------------------------------------------------------------

begin;

-- A1. Sign-up trigger: create the profile row on the server.
--     Email confirmation is on, so sign-up has no session and the app can't
--     write this row itself. The name comes from the signUp metadata
--     (supabase_users_repo.dart: data: {'name': ...}).
--     "on conflict do nothing" (no target) covers both unique constraints
--     (user_id and email): a clash is skipped instead of failing the sign-up.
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
  on conflict do nothing;
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- A2. Backfill the 2 accounts without a profile row (0i). Same values as
--     the trigger. All 9 accounts are the project owner's test accounts.
insert into public.users (user_id, email, name)
select u.id, u.email, coalesce(nullif(trim(u.raw_user_meta_data ->> 'name'), ''), '')
from auth.users u
where not exists (select 1 from public.users p where p.user_id = u.id)
on conflict do nothing;

-- A3. Enable RLS. appointments is already on (0a); repeating is harmless.
alter table public.users             enable row level security;
alter table public.wounds            enable row level security;
alter table public.wound_comparisons enable row level security;
alter table public.appointments      enable row level security;

-- A4. users: read, insert and update own row. No delete in the app.
--     (upsert = insert + update; the trigger now creates the row.)
drop policy if exists "users: read own"   on public.users;
drop policy if exists "users: insert own" on public.users;
drop policy if exists "users: update own" on public.users;

create policy "users: read own" on public.users
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "users: insert own" on public.users
  for insert to authenticated
  with check (user_id = (select auth.uid()));

create policy "users: update own" on public.users
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- A5. wounds: read and insert own. No update or delete in the app yet
--     (updateBoundingBoxes / deleteWound are unimplemented).
drop policy if exists "wounds: read own"   on public.wounds;
drop policy if exists "wounds: insert own" on public.wounds;

create policy "wounds: read own" on public.wounds
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "wounds: insert own" on public.wounds
  for insert to authenticated
  with check (user_id = (select auth.uid()));

-- A6. wound_comparisons: read and insert own.
drop policy if exists "wound_comparisons: read own"   on public.wound_comparisons;
drop policy if exists "wound_comparisons: insert own" on public.wound_comparisons;

create policy "wound_comparisons: read own" on public.wound_comparisons
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "wound_comparisons: insert own" on public.wound_comparisons
  for insert to authenticated
  with check (user_id = (select auth.uid()));

-- A7. appointments: replace the 4 existing policies (0d). They let a user
--     insert appointments directly (skipping book-slot and the calendar),
--     delete them, and change any column.
--     New: read own; update own, status column only, only to 'cancelled'.
--     Inserts come only from book-slot (service role, bypasses RLS).
drop policy if exists "Users can delete their own appointments" on public.appointments;
drop policy if exists "Users can insert their own appointments" on public.appointments;
drop policy if exists "Users can update their own appointments" on public.appointments;
drop policy if exists "Users can view their own appointments"   on public.appointments;
drop policy if exists "appointments: read own"   on public.appointments;
drop policy if exists "appointments: cancel own" on public.appointments;

create policy "appointments: read own" on public.appointments
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "appointments: cancel own" on public.appointments
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and status = 'cancelled'
  );

revoke update on public.appointments from anon, authenticated;
grant  update (status) on public.appointments to authenticated;
-- (Superseded by part D: once cancel-slot is live, the "cancel own" policy
--  and the status grant are removed, so cancelling only goes through it.)

-- A8. Hardening: the app never truncates, references or triggers through
--     the API, and TRUNCATE is not subject to RLS. Supabase grants all
--     privileges to anon and authenticated by default; remove these three.
revoke truncate, references, trigger
  on public.users, public.wounds, public.wound_comparisons, public.appointments
  from anon, authenticated;

commit;

------------------------------------------------------------------------------
-- PART B: storage (one transaction)
--
-- If the SQL editor says "must be owner of table objects", nothing has
-- changed (the transaction rolls back). Then make the same changes in
-- Dashboard > Storage > Policies instead.
------------------------------------------------------------------------------

begin;

-- B0. Not needed: 0l found no stored profile-picture URLs, only a storage
--     path, which the app signs. (If URLs appear later, rewrite them to
--     paths before making a bucket private.)

-- B1. Drop all 9 existing storage policies (0f).
--     profile-picture: SELECT let any signed-in user read every photo.
drop policy if exists "Allow users to view profile pictures"             on storage.objects;
drop policy if exists "Allow users to upload profile pictures"           on storage.objects;
drop policy if exists "Allow users to update their own profile pictures" on storage.objects;
--     profile-picture 'private/' folder: unused (app paths start with the uid).
drop policy if exists "Give users authenticated access to folder 8yg8gq_0" on storage.objects;
drop policy if exists "Give users authenticated access to folder 8yg8gq_1" on storage.objects;
drop policy if exists "Give users authenticated access to folder 8yg8gq_2" on storage.objects;
--     wound-images own-folder select / insert / delete (no update).
drop policy if exists "Give users access to own folder 6inywi_0" on storage.objects;
drop policy if exists "Give users access to own folder 6inywi_1" on storage.objects;
drop policy if exists "Give users access to own folder 6inywi_2" on storage.objects;

-- B2. Both buckets private. wound-images already is (0e).
update storage.buckets set public = false
where id in ('wound-images', 'profile-picture');

-- B3. Own-folder read, upload and update for both buckets.
--     upload(upsert: true) needs insert + select + update;
--     createSignedUrl needs select. No delete in the app.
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

commit;

------------------------------------------------------------------------------
-- PART D: cancel only through cancel-slot (one transaction)
--
-- Run after the cancel-slot edge function is deployed and tested, and the
-- app build that calls it is in use. cancel-slot uses the service role, so
-- it is unaffected; it also deletes the Google Calendar event. A direct REST
-- update (the old app path) could cancel without freeing the slot, which
-- left ghost events on the clinic calendar.
------------------------------------------------------------------------------

begin;

drop policy if exists "appointments: cancel own" on public.appointments;
revoke update (status) on public.appointments from authenticated;

commit;

------------------------------------------------------------------------------
-- NOT CHANGED HERE
-- * Realtime: 0g shows no table in the supabase_realtime publication.
-- * NULL owners: none today (0k). wounds.user_id and appointments.user_id
--   are still nullable; a row with a NULL owner would be invisible to every
--   app user. Setting them NOT NULL is a separate schema change.
------------------------------------------------------------------------------

------------------------------------------------------------------------------
-- PART C: ROLLBACK (commented out). Restores the state from the preflight.
------------------------------------------------------------------------------

-- -- Undo part D only (brings back cancelling by direct update):
-- begin;
-- create policy "appointments: cancel own" on public.appointments
--   for update to authenticated
--   using (user_id = (select auth.uid()))
--   with check (user_id = (select auth.uid()) and status = 'cancelled');
-- grant update (status) on public.appointments to authenticated;
-- commit;
--
-- -- Undo parts A and B (full rollback to the preflight state):
-- begin;
--
-- -- Tables: back to RLS off, except appointments (it was on).
-- alter table public.users             disable row level security;
-- alter table public.wounds            disable row level security;
-- alter table public.wound_comparisons disable row level security;
-- grant update on public.appointments to authenticated;
-- grant truncate, references, trigger
--   on public.users, public.wounds, public.wound_comparisons, public.appointments
--   to anon, authenticated;
--
-- drop policy if exists "appointments: read own"   on public.appointments;
-- drop policy if exists "appointments: cancel own" on public.appointments;
-- create policy "Users can view their own appointments" on public.appointments
--   for select using (auth.uid() = user_id);
-- create policy "Users can insert their own appointments" on public.appointments
--   for insert with check (auth.uid() = user_id);
-- create policy "Users can update their own appointments" on public.appointments
--   for update using (auth.uid() = user_id);
-- create policy "Users can delete their own appointments" on public.appointments
--   for delete using (auth.uid() = user_id);
--
-- -- Trigger (keep it unless it is the problem; the backfilled rows stay).
-- drop trigger if exists on_auth_user_created on auth.users;
-- drop function if exists public.handle_new_user();
--
-- -- Storage: back to the 0f policies and a public profile-picture bucket.
-- drop policy if exists "app files: read own folder"   on storage.objects;
-- drop policy if exists "app files: upload own folder" on storage.objects;
-- drop policy if exists "app files: update own folder" on storage.objects;
-- update storage.buckets set public = true where id = 'profile-picture';
-- create policy "Allow users to view profile pictures" on storage.objects
--   for select to authenticated using (bucket_id = 'profile-picture');
-- create policy "Allow users to upload profile pictures" on storage.objects
--   for insert to authenticated with check (bucket_id = 'profile-picture'
--   and (storage.foldername(name))[1] = auth.uid()::text);
-- create policy "Allow users to update their own profile pictures" on storage.objects
--   for update to authenticated
--   using (bucket_id = 'profile-picture' and (storage.foldername(name))[1] = auth.uid()::text)
--   with check (bucket_id = 'profile-picture' and (storage.foldername(name))[1] = auth.uid()::text);
-- create policy "Give users access to own folder 6inywi_0" on storage.objects
--   for select using (bucket_id = 'wound-images'
--   and (select auth.uid()::text) = (storage.foldername(name))[1]);
-- create policy "Give users access to own folder 6inywi_1" on storage.objects
--   for insert with check (bucket_id = 'wound-images'
--   and (select auth.uid()::text) = (storage.foldername(name))[1]);
-- create policy "Give users access to own folder 6inywi_2" on storage.objects
--   for delete using (bucket_id = 'wound-images'
--   and (select auth.uid()::text) = (storage.foldername(name))[1]);
-- -- (The three unused 8yg8gq 'private/' policies are not restored.)
--
-- commit;
