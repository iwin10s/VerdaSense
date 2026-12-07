# Doctor dashboard: backend and integration plan

Draft, 20 Nov 2026; decisions in §3 confirmed the same day. Nothing here has been applied. Every SQL block is a
proposal to review; apply it by hand in the Supabase SQL editor (as with
`supabase/rls_policies.sql`) only after approval, then record it in
`supabase/`.

Covers the doctor requirements FR_DAU, FR_PAT, FR_WMO, FR_HEA, FR_REC and
FR_DAP (report §5.3.2), and the patient-side FR_DSH_06 (doctor's note).
Design source: Stitch project "VerdaSense Clinical Wound Dashboard".

---

## 1. How the two apps connect

The website and the patient app never call each other. Both are clients of
the same Supabase project:

| Supabase part | Patient app | Doctor website |
|---|---|---|
| Auth | patient accounts (self sign-up) | doctor accounts (created by an admin, no sign-up page) |
| Postgres + RLS | reads/writes own rows | reads all patients' rows; writes notes only |
| Storage (`wound-images`, `profile-picture`) | own folder | read every patient's folder (signed URLs) |
| Realtime | streams `wounds`, `appointments` | subscribes to `wounds`, `appointments`, `doctor_notes` |
| Edge functions | `get-slots`, `book-slot`, `cancel-slot`, `reschedule-slot` | none needed for v1 (see §6) |
| Hugging Face backend | CV, evidence, recommendation (user token) | not called; reads saved snapshots |

The website uses the same Supabase URL and **publishable** key as the app.
The secret key never goes into the website.

## 2. Current state (what blocks the website today)

- Every policy is "own rows only" (`rls_policies.sql` A4–A7, B3;
  `p2c_time_assessments.sql`; `p4c_cache_snapshots.sql`). A signed-in doctor
  would see **nothing**.
- There is no notion of a doctor: no role, no table.
- There is no notes table. The app shows "Awaiting review" everywhere and
  `DoctorNoteCard` is unused.
- One clinic: `clinic_settings` is a single row and there is one clinic
  calendar. So "patients of the doctor's clinic" = all patients. This plan
  keeps that; §9 lists what changes for several clinics.
- `handle_new_user()` creates a `public.users` row for **every** auth
  account, so doctor accounts would also get a patient profile row.

## 3. Decisions (confirmed 20 Nov 2026)

1. **One clinic, every doctor sees every patient.** Matches the single
   `clinic_settings` row.
2. **Doctor accounts are created by the project owner** in Supabase
   (Authentication → Add user → invite), then added to `public.doctors` by
   SQL. No doctor sign-up page.
3. **One note per check; any doctor may edit it.** The note keeps who wrote
   it (`doctor_id`) and who last edited it (`updated_by`). Never deleted from
   the website.
4. **Doctors can't change patient data**: no writes to `wounds`,
   `time_assessments`, `users` or `appointments`.
5. **No doctor "Book Appointment" screen** in v1. It isn't in the
   requirements, and `book-slot` only books for the signed-in user. Remove
   it from the Stitch project.
6. **Google Calendar (FR_DAP_05): both.** The `appointments` table (kept in
   step with the clinic calendar by the existing edge functions) **plus** a
   new read-only edge function, `list-clinic-events`, so events added
   directly in Google Calendar also appear (§6).
7. **Appointment detail panel (Stitch "Appointments", kept as designed).**
   No Reschedule or Cancel for doctors (the owner removes the buttons in
   Stitch); doctors only view appointments. "Reason for visit / Clinical
   notes" is shown only when data exists. Nothing stores it today, so it
   stays hidden in v1; no backend or patient-app change is planned for it.
   The design has no "Not found in Google Calendar" chip or live-update
   toast; the website still adds both (§6 merging, §5.3 realtime), styled
   with the shared `StatusChip` and `Toast`.

### Second round (confirmed 20 Nov 2026)

8. **Tabs are "Checks / Progress / Notes"** everywhere (`?tab=checks`).
9. **Trend copy** is the four `AreaTrendBadge` labels only; when there are
   enough checks comes from `area_trend_rules`. No "Healing trend", no
   "Based on the last 3 checks" (architecture §2.4).
10. **"Change since <date>"** (was "total reduction") is a named rule in
    the `lib/measurement` port; baseline = earliest calibrated check of the
    latest run (the first check unless the measuring method changed). Tissue
    change is shown in percentage points ("+35 pts"), never "%".
11. *(Revised by item 28.2.)* **Live updates: `Toast` with a "View" action only**, never reflowing the
    page under the doctor (architecture §2.9; §5.3 below). This replaces
    the "live-update toast" wording in decision 7.
12. **v1 scope:** no appointment search or filter, no patient roster filter;
    Google Calendar sync shows only as an error state (architecture §10).
13. **"Patient profile" button on every patient-detail screen** (not "View
    only").
14. **Wound components are shared** in `components/wound/` even when one
    feature uses them (architecture §4.5).
15. **Stitch:** the 15 old-theme screens were re-themed to "VerdaSense
    Patient App Tokens" (partly: see architecture §11). The edits to
    Patients – Search No Matches (MRN), Appointments – Empty State (New
    Appointment) and Appointments (Clinical Context & Notes) were reported
    done but are not in the served HTML. The owner switches the project's
    default theme in the Stitch UI. Every deviation is listed in architecture
    §11; the build follows the rules, not Stitch. Hidden screens: §12.

### Third round (confirmed 20 Nov 2026)

16. **Change since <date>**: baseline definition approved; the label names
    the baseline date and the value has an arrow and a word ("Change since
    16 Oct: ↓ 33.3% smaller").
17. **Sample data** in `data/sample/`, implementing the repository
    interfaces, switched by `DATA_SOURCE=sample`; a production build fails
    with `DATA_SOURCE=sample` (architecture §2.2).
18. **Dates** are relative to an injected `now()`; tests pin a fixed now.
19. *(Replaced by item 28.1.)* **Appointment chips:** Upcoming "Booked"; Past shows no chip for
    `confirmed` and "Cancelled" for `cancelled`; never "Completed".
20. **Dev-only "Fire live event" button**, behind the same guard as sample
    data.
21. **Scenarios are the `lib/measurement` test fixtures**; expected values
    come from the Flutter code and the TS port must match exactly
    (architecture §13).
22. **"Change since" shows only with a real trend label** (Getting smaller /
    No clear change / Getting larger); otherwise "—" (fixes S5 and S7).

### Fourth round (confirmed 21 Nov 2026)

23. **Stitch:** no more edits or re-themes through the MCP. The owner makes
    the three content edits (Search No Matches, Appointments – Empty State,
    Appointments panel) in the Stitch UI. The re-theme's orange tertiary
    and the remaining `#004ac6` / 11px are listed as deviations
    (architecture §11).
24. **Sample signed-in doctor** in sample mode, behind the same guard: a
    production build fails if it's enabled.
25. **Auth and access tests run against a local Supabase** (`supabase
    start`) and its mail catcher, never the hosted project. Prerequisite:
    Docker.
26. **Banned-text scan:** "MRN", "UMMC", "Healing trend", "Completed",
    "Default Wound", "HealingVision".
27. **Requirement-to-test map:** architecture §7.1, remapped 21 Nov against
    the report §5.3.2 texts (29 FRs) plus NFR-02 and NFR-03.
28. **Requirement conflicts, closed:**
    1. FR_DAP_02: every appointment chip shows the stored status,
       "Confirmed" or "Cancelled", on Upcoming and Past (replaces decision
       19). Calendar-only entries: name = event title, status = "Added in
       Google Calendar".
    2. Real time (revises decision 11): data updates in place and a `Toast`
       announces it ("New check · View" jumps to it). The doctor's context
       never changes: selected check, open side panel, a note being
       written. Playwright: the new row or point appears within 5 s, no
       reload.
    3. FR_REC_04: the patient's "dashboard" and "analysis screen" are the
       wound detail's Progress and Latest tabs (§7); report wording to
       update (§7).
    4. FR_HEA_03: no UI change; healing status summary = trend label +
       Change since <date> (architecture §7.1).
29. **Patient-app blue everywhere:** the website uses `#2563EB` through the
    tokens (`styles/tokens.ts`); never Stitch's `#004ac6`, which stays an
    architecture §11 deviation.

### Fifth round (confirmed 21 Nov 2026)

30. **Wound-site chips without a dot:** the selected `ChipGroup` chip has a
    filled primary background and semibold text; unselected chips are
    outlined with regular text. No dot. Selection is never colour alone
    (fill + weight + `aria-checked`). Differs from Stitch (architecture §11).
31. **Built auth layout replaces Stitch's** for all four auth states
    (sign-in, sign-in error, reset password, link sent): the owner's
    illustration (`public/brand/auth-illustration.png`, served as
    `auth-illustration.webp`) fills the 896px card from 1024px up, artwork
    on the left and the form on its white right side; preloaded (above the
    fold), decorative (`alt=""`, `aria-hidden`). Below 1024px the
    illustration is hidden and a one-column card sits on the tint
    (`canvas`). Differs from Stitch (architecture §11).
32. **Doctor-facing wording** where the patient app speaks to the patient
    or Stitch has filler (no trend wording added):
    - `WoundSizeChart`: dashed key "Dashed: approx., from the box the
      patient drew" (app: "…you drew"); one check "One check so far. The
      line appears after the next check." (app: "Add another check to see
      a trend"); empty "No checks yet" / "The chart starts with the
      patient's first check." (app: "Take a photo to start tracking");
      method change "Measured differently from here" on one line.
    - `AiRecommendationCard`: none "No recommendation yet for the latest
      check." (Stitch: "record"); blocked "Suggestion withheld" (the app's
      title) + "The safety check held back a dressing suggestion for this
      check."; failed "The recommendation service is unavailable" (the
      app's title) + "The recommendation couldn't be loaded." with "Try
      again"; disclaimer "AI-generated. Review before advising the
      patient." (Stitch).
    - `DoctorNoteCard`: "Check: <date>", "Edited by Dr. <name> · <date>";
      no "Single check note" line (Stitch filler).
33. **Live-update Toast names the patient and wound site:** "New check from
    <name> · <site>" with View (opens that patient), instead of the plain
    "New check · View" example in architecture §2.9. Unnamed sites show as
    "Unnamed wound"; a patient without a name shows as "Unnamed patient".
34. **AI recommendation status → card state (Notes tab, FR_REC_01):** the
    newest `recommendation_snapshots` row for the check's `time_assessments`
    row decides the `AiRecommendationCard` state: `ready` → the
    recommendation (dressing names, explanation, cautions); `safety_blocked`
    → "Suggestion withheld"; `failed` and `interrupted` → "The
    recommendation service is unavailable" with Try again; `pending`,
    `stale`, `review_needed` or no snapshot → "No recommendation yet for the
    latest check." (FR_REC_01 is about the latest check, so an outdated
    snapshot shows none). Owner approved 22 Nov 2026.
35. **Note length 1–2000 characters** after trimming (`NOTE_MAX_LENGTH` in
    the website; the composer shows a counter). The stage 5 SQL keeps the
    same check: `check (char_length(trim(body)) between 1 and 2000)` (§4.4).
36. **Unsaved note text is never dropped silently:** while the composer
    holds unsaved text, switching tab or wound site, editing another note,
    the live Toast's View, a link that leaves the screen and Sign out first
    show the Dialog "Discard unsaved note?" (Keep editing / Discard);
    closing or reloading the browser tab gets the browser's beforeunload
    prompt. Live updates never touch the composer. Owner rule, 22 Nov 2026.
37. **Note drafts autosave per check (browser Back/Forward):** the App
    Router can't cancel Back/Forward, so while typing the composer saves its
    text to `sessionStorage`, one key per check id, debounced (400 ms) and
    flushed when the composer goes away. Returning to that check restores
    the text with the notice "Unsaved draft restored." Drafts are cleared on
    save, on Cancel, on Discard and on sign-out; nothing leaves the browser
    tab. Owner rule, 22 Nov 2026.
38. **Appointments: Upcoming / Past split by Malaysia calendar day**
    (FR_DAP_03): Upcoming is today (`Asia/Kuala_Lumpur`, from the injected
    `now`) and later, soonest first; Past is earlier days, latest first. An
    earlier slot today stays in Upcoming, in the "Today" group (as Stitch
    shows). Owner decision, 22 Nov 2026.
39. **Appointment status from the stored value only:** `confirmed` →
    "Confirmed", `cancelled` → "Cancelled"; any other value → a neutral
    "Status unknown" chip, never a guessed status. Checked read-only on
    22 Nov 2026: the app writes only `confirmed` (book-slot; reschedule-slot
    keeps it) and `cancelled` (cancel-slot; the patient's RLS update may set
    only `cancelled`). Nothing writes `completed`, so there is no chip for
    it (decision 28.1). Owner decision, 22 Nov 2026.
40. **Live appointment Toasts** (FR_DAP_04), with View opening that
    appointment: a new row → "New appointment: <name> · <date, time>"; an
    update to `cancelled` → "Appointment cancelled: <name> · <date, time>";
    any other update → "Appointment updated: <name> · <date, time>". The
    open panel stays open. Owner decision, 22 Nov 2026.
41. **Cancelled appointments are not in Upcoming** (FR_DAP_03): Upcoming
    shows only appointments that will happen. A cancelled appointment is
    hidden until its day has passed, then shows in Past with its
    "Cancelled" chip. A live cancellation still shows its Toast (decision
    40), the row leaves Upcoming in place, and an open panel on it stays
    open. Owner decision, 23 Nov 2026.
42. **No doctor profile page in v1.** Name and specialty show in the
    sidebar (from `doctors`, managed in SQL); a password change goes through
    the reset link and `/update-password`. Owner decision, 23 Nov 2026.
43. **`/update-password`** (FR_DAU_04, where the reset email lands): built
    without a Stitch screen, from "Clinician Password Reset" in the same
    `AuthLayout`. New password + confirm (at least 8 characters, must
    match), "Save password"; an expired or used link shows "This link has
    expired" with "Send a new link". The reset address must be in Auth →
    URL Configuration → Redirect URLs. Owner approved building it,
    23 Nov 2026; the wording is proposed for review.
44. **Calendar event title is "VerdaSense appointment"** (PDPA). No patient
    name is sent to Google: `book-slot` sets that title, `reschedule-slot`
    resets it when moving an event, neither sets a description, and the only
    personal data sent is the attendee email (for the invite). The website
    is unaffected: booked rows take the name from the patient record, and
    the title is shown only for calendar-only events. Existing test events
    are not migrated (no rename script). Owner decision, deployed 7 Dec 2026.

## 4. Database changes (draft SQL)

### 4.1 Doctors table and `is_doctor()`

```sql
begin;

create table public.doctors (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  display_name text not null,          -- shown to patients as "Dr. <display_name>"
  specialty    text,                   -- e.g. "Wound Care"
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);

alter table public.doctors enable row level security;

-- True when the caller is an active doctor. SECURITY DEFINER so policies on
-- other tables can call it without granting access to doctors itself.
create or replace function public.is_doctor()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.doctors d
    where d.user_id = (select auth.uid()) and d.active
  );
$$;
revoke execute on function public.is_doctor() from public, anon;
grant  execute on function public.is_doctor() to authenticated;

-- Any signed-in user may read doctors' names (the patient app shows
-- "Dr. <name>" on notes). No writes through the API: admins use SQL.
create policy "doctors: read" on public.doctors
  for select to authenticated using (true);
revoke all on public.doctors from anon, authenticated;
grant select (user_id, display_name, specialty, active) on public.doctors to authenticated;

commit;

-- Adding a doctor (after inviting the account in the dashboard):
-- insert into public.doctors (user_id, display_name, specialty)
-- values ('<auth user id>', 'Saw', 'Wound Care');
-- delete from public.users where user_id = '<auth user id>';  -- see 4.2
```

### 4.2 Keep doctors out of the patient roster

`handle_new_user()` gives every account a `public.users` row. Two options:

- **A (recommended):** leave the trigger alone, delete the doctor's
  `public.users` row when adding them to `doctors`, and have the roster
  query exclude doctors anyway:
  `users where user_id not in (select user_id from doctors)`.
- B: change the trigger to skip accounts created with
  `raw_user_meta_data ->> 'role' = 'doctor'` (invite with that metadata).

### 4.3 Doctor read access (RLS)

Policies are additive: the existing "own" policies stay, these add doctor
reads.

```sql
begin;

create policy "users: doctors read" on public.users
  for select to authenticated using (public.is_doctor());

create policy "wounds: doctors read" on public.wounds
  for select to authenticated using (public.is_doctor());

create policy "time_assessments: doctors read" on public.time_assessments
  for select to authenticated using (public.is_doctor());

create policy "recommendation_snapshots: doctors read" on public.recommendation_snapshots
  for select to authenticated using (public.is_doctor());

create policy "retrieval_snapshots: doctors read" on public.retrieval_snapshots
  for select to authenticated using (public.is_doctor());

create policy "appointments: doctors read" on public.appointments
  for select to authenticated using (public.is_doctor());

-- Storage: signed URLs for photos, outlines, tissue maps and profile pictures.
create policy "app files: doctors read" on storage.objects
  for select to authenticated
  using (bucket_id in ('wound-images', 'profile-picture') and public.is_doctor());

commit;
```

`wound_comparisons` stays patient-only (no doctor requirement uses it).
If the SQL editor refuses the storage policy ("must be owner"), add it in
Dashboard → Storage → Policies, as in `rls_policies.sql` part B.

### 4.4 Doctor notes

One note per check. `patient_id` is stored so the patient's read policy
doesn't need a join.

```sql
begin;

-- wound_id must match public.wounds.id's type (check first, as
-- p2c_time_assessments.sql does; bigint shown here).
create table public.doctor_notes (
  id          uuid primary key default gen_random_uuid(),
  wound_id    bigint not null unique references public.wounds (id) on delete cascade,
  patient_id  uuid   not null references auth.users (id) on delete cascade,
  doctor_id   uuid   not null references public.doctors (user_id),  -- author
  body        text   not null check (char_length(trim(body)) between 1 and 2000),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  updated_by  uuid   references public.doctors (user_id)            -- last editor; null until edited
);

create index doctor_notes_patient_idx on public.doctor_notes (patient_id, created_at desc);

alter table public.doctor_notes enable row level security;

-- Patients read notes on their own checks (FR_REC_04, FR_DSH_06).
create policy "doctor_notes: patient reads own" on public.doctor_notes
  for select to authenticated using (patient_id = (select auth.uid()));

-- Doctors read all notes, write a note for any patient's check, and edit
-- any note (decision 3; FR_REC_03, FR_REC_05).
create policy "doctor_notes: doctors read" on public.doctor_notes
  for select to authenticated using (public.is_doctor());

create policy "doctor_notes: doctors insert" on public.doctor_notes
  for insert to authenticated
  with check (
    public.is_doctor()
    and doctor_id = (select auth.uid())
    and exists (select 1 from public.wounds w
                where w.id = doctor_notes.wound_id and w.user_id = doctor_notes.patient_id)
  );

create policy "doctor_notes: doctors edit" on public.doctor_notes
  for update to authenticated
  using (public.is_doctor())
  with check (public.is_doctor());

-- Only the body can change through the API; the trigger stamps who and when.
revoke all on public.doctor_notes from anon, authenticated;
grant select, insert on public.doctor_notes to authenticated;
grant update (body) on public.doctor_notes to authenticated;

create or replace function public.doctor_notes_stamp_edit()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  new.updated_by = (select auth.uid());
  return new;
end; $$;

create trigger doctor_notes_stamp_edit before update on public.doctor_notes
  for each row execute function public.doctor_notes_stamp_edit();

commit;
```

The website shows "Dr. <author>" and, once edited, "Edited by Dr. <editor>,
<date>". Edits overwrite the text (no version history in v1).

### 4.5 Realtime

Realtime respects RLS, so the policies above decide who receives which
change.

```sql
alter publication supabase_realtime add table public.wounds;        -- if not already
alter publication supabase_realtime add table public.appointments;  -- if not already
alter publication supabase_realtime add table public.doctor_notes;
```

Check first: `select tablename from pg_publication_tables where pubname = 'supabase_realtime';`
(the app's `.stream()` calls suggest `wounds` and `appointments` are in).

### 4.6 Auth settings

- Authentication → URL configuration: add the website's URL (and
  `http://localhost:3000` for development) to the redirect allow list, so
  doctors' password-reset links open the website (FR_DAU_04).
- Optionally give doctors a separate email template.

## 5. The website

### 5.1 Stack (suggested)

- Next.js (App Router) or Vite + React, TypeScript, Tailwind using the
  patient app's tokens (Stitch prompt 1), `@supabase/supabase-js`.
- Recharts or Chart.js for the area chart.
- Hosting: Vercel or Netlify. Environment: `NEXT_PUBLIC_SUPABASE_URL`,
  `NEXT_PUBLIC_SUPABASE_KEY` (publishable). No secret key.
- After sign-in, call `is_doctor()` (`supabase.rpc('is_doctor')`); if false,
  sign out with "This account isn't a clinician account." Patients can't
  read other patients' data anyway, but they shouldn't see the dashboard.

### 5.2 Screens → data → requirements

| Screen | Reads | Writes | Requirements |
|---|---|---|---|
| Sign in, Reset password | Auth | Auth | FR_DAU_01–05 |
| Patients | `users` (excluding doctors) + latest `wounds` per patient + `doctor_notes` exists | – | FR_PAT_01, 02, 04 |
| Patient profile panel | `users` row, `clinic_settings` | – | FR_PAT_03 |
| Checks tab | `wounds` for patient + site; signed URLs for photo / outline / tissue map | – | FR_WMO_01–04 |
| Progress tab | `wounds` (area = `total_pixels / pixelsPerCm²`, same rule as `lib/measurement`), tissue composition | – | FR_HEA_01–04 |
| Notes tab | `recommendation_snapshots`, `time_assessments`, `doctor_notes` | `doctor_notes` insert / update | FR_REC_01–05 |
| Appointments + detail panel | `appointments` + `users` (names, phone), plus `list-clinic-events` | – (view only, decision 7) | FR_DAP_01–03, 05 |
| Live updates | Realtime on `wounds`, `appointments`, `doctor_notes` | – | FR_WMO_05, FR_HEA_05, FR_DAP_04 |

**Measurement must match the app.** Port `lib/measurement/wound_area.dart`
and `area_trend_rules.dart` to TypeScript with the same unit-test cases, so
both apps show the same cm² and the same "Getting smaller / No clear
change / Getting larger" trend. The `wounds.wound_area_cm2` column is not
written by the app and must not be used.

**Wound sites:** the app groups checks by `wound_type` ("Default Wound"
shown as "Unnamed wound"); the website's wound chips do the same.

**v1 scope (decision 12):** Patients has name search only (no filter);
Appointments has no search or filter.

### 5.3 Realtime pattern

```ts
supabase.channel('doctor-feed')
  .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'wounds' },
      (p) => {
        invalidateChecks(p.new.user_id);            // list and chart update in place
        showToast({ message: 'New check', action: { label: 'View', onClick: () => openCheck(p.new) } });
      })
  .on('postgres_changes', { event: '*', schema: 'public', table: 'appointments' },
      () => {
        invalidateAppointments();                   // rows update in place
        showToast({ message: 'Appointments changed' });
      })
  .subscribe();
```

Item 28.2: data updates in place within 5 s and the `Toast` announces it.
The doctor's context never changes: the selected check, an open side panel
and a note being written stay as they are.

## 6. Google Calendar (FR_DAP_05): table plus calendar

**A. The `appointments` table.** `book-slot`, `reschedule-slot` and
`cancel-slot` already create, move and cancel the clinic calendar event for
every app booking and store its `google_event_id`. The website reads the
table and listens for changes (FR_DAP_01–04).

**B. New edge function `list-clinic-events` (read-only).**

- Input: `{ from: "2026-11-01", to: "2026-12-31" }` (dates, Malaysia time),
  at most 90 days.
- Auth: resolve the caller's JWT to a user (as `book-slot` does), then
  check they're an active doctor (`doctors` row, `active`). Otherwise 403.
- Google: same credentials as the other functions (`GOOGLE_CLIENT_ID`,
  `GOOGLE_CLIENT_SECRET`, `GOOGLE_REFRESH_TOKEN`, `CLINIC_CALENDAR_ID`);
  `events.list` with `singleEvents=true`, `orderBy=startTime`,
  `timeZone=Asia/Kuala_Lumpur`. Read-only: no inserts, patches or deletes.
- Output: `{ events: [{ eventId, start, end, title, status, meetLink,
  attendeeEmails, appointmentId | null, appointmentStatus | null }] }`.
  `appointmentId` and `appointmentStatus` are filled when an `appointments`
  row has that `google_event_id`; `appointmentStatus` is the stored value
  ('confirmed' / 'cancelled') passed through unchanged (owner's batch
  instruction, 22 Nov 2026: "returning stored appointment status").
  Errors: 401 not signed in, 403 not an active doctor, 400 bad range,
  502 when Google (`calendar_unavailable`) or the database check fails.
- No writes to the database; no patient data beyond what the calendar
  event already holds.

**Merging on the website:** start from the table rows (they have the
patient, type and status the app knows). Add calendar events whose
`eventId` matches no row as "Added in Google Calendar" entries, with only
the event's title, time and Meet link. If a row's event is missing or
cancelled in the calendar, show a warning chip "Not found in Google
Calendar" rather than hiding it. Refresh the calendar part on load and
every few minutes; the table part is realtime. Calendar sync status
appears only when the calendar call fails (decision 12); there is no
"synced" indicator.

New edge functions are on the ask-first list (CLAUDE.md); decision 6
approves this one. Deploy it like the others (`supabase functions deploy
list-clinic-events`), with "Verify JWT" on.

## 7. Patient app changes (after the backend)

**Built 7 Dec 2026 (Stage 8; patient-app inventory decision AW).** Owner
decisions: the patient sees the note's **author** (not the editor) and the
last-edit date; Progress shows the note of the newest check that has one.

These touch `packages/wound_repository` (ask-first in CLAUDE.md):

1. `DoctorNote` model + `Stream<List<DoctorNote>> watchDoctorNotes()` (own
   notes, newest first) in `WoundRepository` and `SupabaseWoundsRepo`.
2. Doctor names via `doctors.display_name`; display with
   `formatDoctorName` ("Dr. " + name; hide the line when missing).
3. Blocs map notes to `ReviewStatus`: a check with a note → reviewed; without
   → "Awaiting review" (as now).
4. Show `DoctorNoteCard` on the Latest tab (that check's note) and Progress
   (latest note for the wound). Inventory decision 12 already specifies this.
   These are FR_REC_04's "analysis screen" and "dashboard" after the
   redesign, both tabs of the wound detail screen (`WoundDetailScreen`, tabs
   Latest / Progress / Compare):
   - "analysis screen" = **Latest** tab, `AnalysisResultsScreen`
     (`lib/screens/analysis/views/analysis_results_screen.dart`), also opened
     for one check from Progress;
   - "dashboard" = **Progress** tab, `DashboardScreen`
     (`lib/screens/dashboard/views/dashboard_screen.dart`). The old
     Dashboard tab was replaced by per-wound detail (FR_DSH_01, "Changed by
     redesign").

   **Report wording to update** (changed by redesign): FR_HOM_05, FR_HOM_06,
   FR_DSH_01, FR_PRO_04 (handover §1), and now FR_REC_04: "the patient's
   dashboard and analysis screen" → "the wound's Progress and Latest tabs".
5. Tests: repository mapping, bloc mapping, widget states (note / no note /
   no doctor name).

This turns FR_DSH_06 from "Not met" to "Met" on the test sheet.

## 8. Order of work

1. Confirm the decisions in §3.
2. Apply §4.1–4.6 in a test way first: create one doctor account, run the
   checks in §8.1. Record the applied SQL in `supabase/doctor_access.sql`.
3. Website: auth + Patients + Checks (FR_DAU, FR_PAT, FR_WMO).
4. Website: Progress with the ported measurement rules (FR_HEA).
5. Website: Notes (FR_REC_01–03, 05), then the patient app's note display
   (§7, FR_REC_04 / FR_DSH_06).
6. `list-clinic-events` edge function (§6 B), then website Appointments +
   realtime (FR_DAP).
7. Add a "Doctor dashboard" tab to the requirements test sheet and test.

### 8.1 RLS checks before building on it

Run as each account (Supabase SQL editor with `set request.jwt.claims`, or
from a small script with real sign-ins), following `supabase/rls_test_plan.md`:

| As | Check | Expect |
|---|---|---|
| Patient A | select wounds / notes of patient B | 0 rows |
| Patient A | insert into doctor_notes | refused |
| Patient A | select own doctor_notes | own rows only |
| Doctor | select users / wounds / appointments | all patients |
| Doctor | update wounds or appointments | refused |
| Doctor | insert note for a check, with patient_id of another patient | refused |
| Doctor 2 | update Doctor 1's note | allowed; `updated_by` = Doctor 2, `doctor_id` unchanged |
| Doctor | update a note's `doctor_id` or `patient_id` | refused (column grant) |
| Patient A | call `list-clinic-events` | 403 |
| Doctor | signed URL for a patient's photo | works |
| Signed out (anon) | any of the above | nothing |
| Realtime | patient A subscribes to wounds | sees only own inserts |

## 9. Later: several clinics

Add `clinics (id, name, address, calendar_id)`, `users.clinic_id`,
`doctors.clinic_id`, and change `is_doctor()` checks to
`is_doctor_of(patient_clinic_id)`. Edge functions would pick the calendar
per clinic instead of `CLINIC_CALENDAR_ID`. Not needed for the FYP.

## 10. Security notes

- `is_doctor()` is `security definer` with an empty `search_path`, so it
  can't be hijacked by objects in other schemas.
- Doctors get **read** on patient data and **write** only on
  `doctor_notes(body)`; nothing lets a doctor alter measurements, photos or
  bookings. `list-clinic-events` only reads the calendar.
- Deactivate a doctor with `update doctors set active = false`; access stops
  at their next request.
- Patient data on the website is identifiable health data: serve it over
  HTTPS only, keep sessions short (Supabase JWT expiry), and don't log it.
