-- Batch 8b — appointments: type, clinic settings, no double booking
-- (decision AP, design/component_inventory.md). Run by hand in the Supabase
-- SQL editor, in order, one part at a time. NOT run automatically.
--
-- Safe for the live phase2 app: every new column is optional or has a
-- default, so book-slot calls without a type keep working (missing type =
-- in clinic).

-- ---------------------------------------------------------------------------
-- PART 0 · Preflight (read only). Run first and check the results.
-- ---------------------------------------------------------------------------

-- 0a. Confirmed appointments that already share a slot. The unique index in
--     part 3 can't be created while any row comes back. Expect 0 rows; if
--     not, decide per pair which one to cancel (don't delete).
select date, time, count(*) as confirmed_in_slot, array_agg(id) as ids
from public.appointments
where status = 'confirmed'
group by date, time
having count(*) > 1;

-- 0b. Column types the index and the functions rely on (expect date / time
--     without time zone / text).
select column_name, data_type, is_nullable
from information_schema.columns
where table_schema = 'public' and table_name = 'appointments'
  and column_name in ('date', 'time', 'status', 'google_event_id', 'meet_link');

-- 0c. Every distinct stored time, as text, with its row count. The unique
--     index compares (date, time) exactly, so every slot must be stored the
--     same way ('09:00:00', '10:00:00', … from book-slot's `${time}:00`).
--     Expect only whole hours 09:00:00–16:00:00. Anything else (e.g.
--     '10:00:00.5', '10:30:00', or a text column holding '10:00' next to
--     '10:00:00') means two bookings of one slot might not clash: stop and
--     tell me before part 3.
select time::text as stored_time,
       pg_typeof(time)::text as stored_type,
       count(*) as rows,
       count(*) filter (where status = 'confirmed') as confirmed
from public.appointments
group by time
order by time;

-- ---------------------------------------------------------------------------
-- PART 1 · Appointment type and location.
-- ---------------------------------------------------------------------------
-- appointment_type: 'in_clinic' | 'video'. Existing rows become in_clinic
-- (their old Meet links stay hidden in the app).
-- location: the clinic address copied at booking time (in clinic only), so a
-- later clinic address change doesn't rewrite past appointments.
alter table public.appointments
  add column if not exists appointment_type text not null default 'in_clinic';

alter table public.appointments
  drop constraint if exists appointments_type_check;
alter table public.appointments
  add constraint appointments_type_check
  check (appointment_type in ('in_clinic', 'video'));

alter table public.appointments
  add column if not exists location text;

-- Patients still can't change these: the only patient UPDATE grant is on
-- status (rls_policies.sql A7 / part D). Writes come from the edge
-- functions (service role).

-- ---------------------------------------------------------------------------
-- PART 2 · clinic_settings (single row).
-- ---------------------------------------------------------------------------
-- One clinic calendar (CLINIC_CALENDAR_ID), so one row. `id` is always true,
-- so a second row can't be inserted.
create table if not exists public.clinic_settings (
  id         boolean primary key default true check (id),
  name       text not null,
  address    text,
  phone      text,
  maps_url   text,
  updated_at timestamptz not null default now()
);

alter table public.clinic_settings enable row level security;

-- Signed-in users can read it; nobody can write it from the app (no insert /
-- update / delete policies, and the grants are revoked). Edit it in the
-- dashboard; edge functions read it with the service role.
drop policy if exists "clinic_settings: read" on public.clinic_settings;
create policy "clinic_settings: read" on public.clinic_settings
  for select to authenticated
  using (true);

revoke all on public.clinic_settings from anon, authenticated;
grant select on public.clinic_settings to authenticated;

-- Fill in the real clinic details before running (placeholders on purpose,
-- so nothing invented ends up in the live table):
-- insert into public.clinic_settings (name, address, phone, maps_url)
-- values ('<clinic name>', '<address>', '<phone>', '<https://maps.google.com/...>')
-- on conflict (id) do update
--   set name = excluded.name, address = excluded.address,
--       phone = excluded.phone, maps_url = excluded.maps_url,
--       updated_at = now();

-- ---------------------------------------------------------------------------
-- PART 3 · No double booking.
-- ---------------------------------------------------------------------------
-- One confirmed appointment per slot. book-slot and reschedule-slot claim
-- the row first; a second claim on the same slot fails with 23505 and is
-- shown as "That time was just taken…". Cancelled / completed rows don't
-- block the slot.
create unique index if not exists appointments_one_confirmed_per_slot
  on public.appointments (date, time)
  where status = 'confirmed';

-- ---------------------------------------------------------------------------
-- ROLLBACK (only if needed; run in reverse order).
-- ---------------------------------------------------------------------------
-- drop index if exists public.appointments_one_confirmed_per_slot;
-- drop table if exists public.clinic_settings;
-- alter table public.appointments drop constraint if exists appointments_type_check;
-- alter table public.appointments drop column if exists location;
-- alter table public.appointments drop column if exists appointment_type;
