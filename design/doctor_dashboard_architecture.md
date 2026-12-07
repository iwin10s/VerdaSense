# VerdaSense Clinic: architecture and codebase principles

Draft, 20 Nov 2026. The website for doctors (Stitch project "VerdaSense
Clinical Wound Dashboard"). This file moves to the website repo
(`~/verdasense-doctor`) as `ARCHITECTURE.md` when the repo is created; the
backend plan is `design/doctor_dashboard_plan.md`.

Product name in all UI: **VerdaSense Clinic**. Never "HealingVision".

---

## 1. Stack

| Part | Choice |
|---|---|
| Framework | Next.js (App Router), TypeScript `strict` |
| Backend | Supabase (same project as the patient app) via `@supabase/ssr` and `@supabase/supabase-js` |
| Styling | Tailwind CSS, theme built from the patient app's tokens; `class-variance-authority` for variants, `clsx` + `tailwind-merge` as `cn()` |
| Server state | TanStack Query |
| Forms | React Hook Form + Zod |
| Charts | Recharts |
| Icons | `lucide-react` (one icon set) |
| Tests | Vitest + React Testing Library; Playwright for end-to-end |
| Quality | ESLint (Next + TypeScript + import order), Prettier |
| Hosting | Vercel, region nearest the Supabase project |

Adding a dependency needs a reason written in the pull request. No second
UI kit, icon set, chart library or date library.

---

## 2. Principles

These mirror the patient app's rules (CLAUDE.md) so both codebases read the
same way.

### 2.1 One direction of dependencies

```
app/ (routes)  →  features/  →  components/  →  lib/ , styles/
                      ↓
                    data/  →  Supabase
```

- A layer imports only from layers to its right or below it. Never back.
- `components/` never imports `features/`, `data/` or Supabase.
- `features/<a>` never imports `features/<b>`. Shared code moves down to
  `components/` (UI) or `lib/` (logic).
- Routes in `app/` are thin: read params, check the session, render one
  feature screen. No business logic, no fetching beyond what the screen
  needs passed in.

### 2.2 Components are presentational

Shared components (`components/`):

- take plain values and callbacks as props (`area: number | null`,
  `onSelect: (id: string) => void`);
- never fetch, never touch Supabase, TanStack Query, the router or
  `features/`;
- may keep ephemeral UI state only (open/closed, hover, tooltip, show more);
- contain no sample data and no default data values. Sample data lives only
  in `data/sample/`, the dev gallery (§8) and tests;
- render sensibly when optional data is missing (§2.6).

Feature components (`features/<feature>/components/`) may use the feature's
hooks, but still pass plain values down to shared components.

**Sample data** (`data/sample/`): sample repositories implement the same
`data/` repository interfaces and are chosen by `DATA_SOURCE=sample`.
Defaults (owner's batch, 22 Nov 2026: "Keep DATA_SOURCE=sample as the
default everywhere", "Don't switch the default to supabase"): sample when
`DATA_SOURCE` is unset on the dev server; unset in a production build means
not connected (every call fails clearly); Supabase only with
`DATA_SOURCE=supabase`. A production build **fails** when `DATA_SOURCE=sample`
(checked in `next.config.ts` at build time), and the sample modules are only
imported behind that switch. Sample rows are database-shaped and go through
the same Zod parsers and `lib/measurement`; they never store a cm² value.
Values are neutral demo data: no real clinics, no real-looking emails or
phone numbers. The dev-only **"Fire live event"** button (sends a sample new
check or appointment change through the realtime path) and the **sample
signed-in doctor** (a fake session, so every dashboard screen runs end to end
without Supabase Auth) use the same guard: a production build fails if
either is enabled.
Dates come from an injected `now()` (a `Clock` passed down from the data
layer); sample data is relative to it, and tests pin a fixed `now`.

### 2.3 Data access in one place

- All Supabase reads and writes live in `data/` repositories, one file per
  domain (`patients.ts`, `checks.ts`, `notes.ts`, `appointments.ts`,
  `calendar.ts`, `storage.ts`).
- Repositories return **domain types** (`Check`, `Patient`, `DoctorNote`),
  never raw rows. Rows are parsed with Zod at the boundary, so a schema
  change fails loudly in one place.
- Database types are generated (`supabase gen types typescript`) into
  `data/database.types.ts`; never hand-written.
- Components and hooks never build queries or table names.

### 2.4 Logic is pure and tested

- Measurement and trend rules live in `lib/measurement/` as pure
  TypeScript, ported from the patient app's `lib/measurement/` with the same
  test cases. Both apps must show the same cm², change and trend for the same
  check. `wounds.wound_area_cm2` is never used.
- Formatting lives in `lib/format/` (dates, times, areas, deltas, names),
  mirroring `lib/components/formatters.dart`: "14 Oct 2026", "2:00 PM",
  "18.4 cm²", Malaysia time (`Asia/Kuala_Lumpur`).
- No calculations inside JSX. A component receives the computed value.
- **Trend copy** is only the four `AreaTrendBadge` labels: "Getting
  smaller", "No clear change", "Getting larger", "Not enough checks yet".
  When there are enough checks comes only from `area_trend_rules` (today: at
  least 2 calibrated checks of the latest run, 14+ days apart). No other
  trend wording ("Healing trend", "Based on the last 3 checks", "Not enough
  data", "Decreasing / Stable / Increasing") and no rule numbers in the UI.
- **Change since <date>** is a named rule in `lib/measurement`
  (`changeSinceBaseline`): `(latest − baseline) / baseline`, where the
  baseline is the **earliest calibrated check of the latest run** (same
  measuring method as the latest check, trend rule 1b). That is the first
  check unless the method changed. It is shown **only when the trend shows
  one of the three real labels** (Getting smaller / No clear change /
  Getting larger); with "Not enough checks yet", fewer than 2 such checks or
  a baseline of 0 it is "—". Label "Change since 16 Oct"; value from
  `formatChangeSince`: an arrow **and** a word, one decimal: "↓ 33.3%
  smaller", "↑ 24.4% larger" ("→ 0.0% no change" when it rounds to zero).
  Never colour or arrow alone. Website-only for now: the patient app has no
  equivalent, so it gets its own unit tests (§13).
- **Tissue change** is a difference in percentage points, shown as
  "+35 pts" (`formatTissueChange`), never as "%".

### 2.5 Design tokens only

- Colours, type sizes, radii and spacing come from `styles/tokens.ts`.
  Tailwind v4 reads them from the `@theme` block in `app/globals.css`
  (no `tailwind.config.ts`); a test keeps the two equal, and `cn()`
  registers the same token names with tailwind-merge. Values match the
  patient app's `lib/theme/` (canvas `#F7FAFF`, primary `#2563EB`,
  headings `#163B65`, tissue red/yellow/near-black, 12px card radius…).
- Tokens added for the website: colour `chart-fill` (`#2563EB14`, the
  app's chartFill), spacing `chart` (240px chart height), aspect `frame`
  (16 / 10, the check image).
- **No arbitrary values**: no `text-[#64748B]`, `text-[13px]`,
  `rounded-[10px]`, inline `style={{ color }}`. Lint blocks them.
- Body and table text at least 14px; captions at least 12px.
- Status is never colour alone: pair it with an icon or a word.

### 2.6 Missing data

- "—" only for a missing number (area, delta, percent).
- A missing name, date or text hides its line.
- Doctor names are "Dr. " + the display name from data
  (`formatDoctorName` returns null when there's none; never derive a
  surname).
- Every list has an empty state, a loading state and an error state with a
  readable message and a retry. Never show raw error text.

### 2.7 Server and client components

- Default to server components. Add `"use client"` only for interactivity
  (forms, tabs, charts, realtime, TanStack Query).
- Keep `"use client"` boundaries low in the tree: a page stays on the
  server, the interactive panel inside it is a client component.
- Server-only modules (`data/server/`, anything using cookies) import
  `server-only` so they can't leak into the browser bundle.

### 2.8 State

| Kind | Where |
|---|---|
| Data from Supabase | TanStack Query, via feature hooks (`usePatients`, `useChecks`) |
| What's selected and filtered (tab, wound site, search, Upcoming/Past) | URL search params, so views can be bookmarked and refreshed |
| Ephemeral UI (dialog open, hover) | local `useState` |
| Session | Supabase cookies via `@supabase/ssr`; read on the server |

No global store (Redux, Zustand) unless a real need appears.

### 2.9 Realtime

- One hook per subscription in `features/*/hooks/` (e.g.
  `useLiveChecks(patientId)`), which subscribes on mount, unsubscribes on
  unmount, and **invalidates TanStack Query keys** rather than patching
  data by hand.
- **Live updates apply in place, announced by a `Toast`** ("New check ·
  View"; View jumps to it). Data refetches on the event, so new rows and
  chart points appear within 5 s without a reload. It **never changes the
  doctor's context**: the selected check stays selected, an open side panel
  stays open, and a note being written keeps its text and focus. No banners
  are pushed into the page.
- Query keys come from one factory per feature (`checkKeys.list(patientId)`),
  never string literals scattered around.

### 2.10 Security

- Only the publishable Supabase key in the browser. The secret key is
  never in this repo or in Vercel environment variables.
- Every route under `(dashboard)` is protected in middleware: no session →
  sign-in; signed in but not a doctor (`is_doctor()` false) → signed out
  with a message.
- Row Level Security is the real boundary; the website adds checks, it
  doesn't replace them.
- No patient data in logs, analytics or error reports. Signed image URLs
  are short-lived and never cached publicly.

### 2.11 Readability

- One component per file; the file is named after it (`StatusChip.tsx`).
- Aim for files under ~200 lines; split when a file does two jobs.
- Names say what things are for the user, not how they're built
  (`WoundSizeTrend`, not `AreaRegressionWidget`).
- Comments explain *why*, not what. Each shared component starts with a
  one-paragraph doc comment: what it shows, its variants, what it never does.
- Text the user sees lives in the feature's `copy.ts` (one place per
  feature), so wording can be reviewed and matched to the patient app.
- Imports use the `@/` alias, never `../../../`.
- Variants are typed unions or `cva` variants (`tone: "success" | "warning"
  | "danger" | "neutral"`), never free strings or booleans like
  `isGreen`.

### 2.12 Design fidelity

- Stitch is the visual source for layout, spacing, hierarchy, component look
  and copy. Match it closely; deviate only for the §11 items and the token
  rules (§2.5).
- For every screen built: screenshot the Stitch screen and the built page at
  the same width (1280px, the Stitch desktop frame) and save them side by
  side as `docs/fidelity/<screen>.png` in the website repo. The stop summary
  lists the image path and every visible difference with its reason (a §11
  item or a token rule). Any difference without a reason is a bug.
- Then check the page at 1024px: nothing overflows or overlaps. This is a
  layout check, not a fidelity check.

---

## 3. Folder structure

```
verdasense-doctor/
├─ app/
│  ├─ (auth)/
│  │  ├─ sign-in/page.tsx
│  │  ├─ reset-password/page.tsx
│  │  └─ update-password/page.tsx        # link from the reset email
│  ├─ (dashboard)/
│  │  ├─ layout.tsx                       # AppShell: sidebar + top bar
│  │  ├─ patients/page.tsx
│  │  ├─ patients/[patientId]/page.tsx    # ?tab=checks|progress|notes&site=…
│  │  └─ appointments/page.tsx            # ?view=upcoming|past
│  ├─ dev/{page,gallery/page,auth/page}.dev.tsx  # dev server only (§8)
│  ├─ layout.tsx
│  └─ globals.css
├─ middleware.ts                          # session refresh + route protection
├─ components/                            # shared, presentational (§4)
│  ├─ ui/                                 # generic building blocks
│  ├─ wound/                              # wound-specific displays
│  ├─ layout/                             # shell pieces
│  └─ index.ts                            # the only import path for screens
├─ features/
│  ├─ auth/
│  ├─ patients/
│  ├─ patient-detail/
│  │  ├─ components/                      # ChecksTab, ProgressTab, NotesTab…
│  │  ├─ hooks/                           # useChecks, useLiveChecks, useNotes
│  │  ├─ queries.ts                       # query keys + query functions
│  │  └─ copy.ts
│  └─ appointments/
├─ data/
│  ├─ supabase/                           # browser and server clients
│  ├─ server/                             # server-only helpers
│  ├─ patients.ts  checks.ts  notes.ts  appointments.ts  calendar.ts  storage.ts
│  ├─ types.ts                            # domain types
│  └─ database.types.ts                   # generated
├─ lib/
│  ├─ measurement/                        # ported from the app, unit-tested
│  ├─ format/                             # dates, areas, names
│  └─ cn.ts
├─ styles/tokens.ts
├─ tests/e2e/                             # Playwright, named by requirement ID
└─ ARCHITECTURE.md
```

---

## 4. Shared components

Names follow the patient app's components where one exists, so the two
codebases map one to one. "App" column = the Flutter component it mirrors.

### 4.1 Generic (`components/ui/`)

| Component | App | Variants and notes |
|---|---|---|
| `Button` | AppButton | primary, secondary, tonal, text, destructive; sizes md / sm; `loading` |
| `Card` | AppCard | padding md / lg / none |
| `TextField` | AppTextField | text, password (show/hide), multiline with counter; label above; error with icon |
| `SearchField` | – | debounced value + `onChange`; clear button |
| `StatusChip` | StatusChip | tone success / warning / danger / primary / neutral; icon required |
| `InfoBanner` | InfoBanner | info / success / warning / danger; optional title and action |
| `StateView` | StateView | loading / empty / error / success; inline or full page; optional action |
| `SectionHeader` | SectionHeader | title, overline; trailing text or action |
| `Tabs` | SegmentedControl | underline tabs (patient detail: Checks / Progress / Notes), segmented (Upcoming / Past) |
| `ChipGroup` | SelectChip | single-select chips (wound sites); selected = filled + semibold, no dot (plan §3 decision 30) |
| `DataTable` | – | typed columns, row click, loading / empty slots, sticky header; group header rows ("Today, 20 Oct") |
| `Pagination` | – | page, total, onChange; 40px targets |
| `Avatar` | AppAvatar | photo or initials; sm / md / lg; optional `icon` instead of the person icon (calendar-only appointments) |
| `Dialog` | AppDialog | confirm / info; focus trap |
| `SidePanel` | AppSheet | right-hand drawer (patient profile, appointment detail) |
| `Toast` | – | via one provider; success / info / error; optional action ("View"); announces live updates (§2.9) |
| `Skeleton` | – | row, card and chart shapes |
| `StatTile` | StatTile | label + value (+ caption) |
| `ListRow` | ListRow | label above, grey value; line hidden when the value is missing; side panels (patient profile, appointment detail) |

### 4.2 Wound displays (`components/wound/`)

| Component | App | Notes |
|---|---|---|
| `WoundImageFrame` | WoundImageFrame | views Photo / Outline / Tissue map; loading, missing, error; zoom action |
| `ImageViewer` | FullScreenImageViewer | full-screen zoom |
| `WoundThumbnail` | WoundThumbnail | sizes; loading / missing |
| `MetricValue` | MetricValue | "18.4 cm²", approximate "approx. 13.0 cm²" (as §13 and the app; not "≈"), missing "—" |
| `AreaDeltaChip` | AreaDeltaChip | "↓ 2.1 cm² since 7 Oct"; cm² / px² |
| `AreaTrendBadge` | AreaTrendBadge | Getting smaller / No clear change / Getting larger / Not enough checks yet; the only trend copy (§2.4) |
| `TissueCompositionBar` | TissueCompositionBar | full / compact; not-available state; no text inside segments |
| `TissueLegend` | TissueLegend | with / without percentages |
| `WoundSizeChart` | WoundSizeChart | Recharts line; empty and one-point states; highlighted newest point |
| `CheckListRow` | CheckListRow | thumbnail, date, time, area, review status; optional `delta` and `tissueSummary` ("Granulation 65%", neutral text) so one row serves Checks and Notes; default / compact |
| `ReviewChip` | ReviewChip | Awaiting review / Note added (+ "Dr. name") |
| `DoctorNoteCard` | DoctorNoteCard | text, author, edited by, date |
| `AiRecommendationCard` | (recommendation screen) | dressing categories, reason, cautions, sources, disclaimer; states ready / none / blocked (safety check) / failed (optional Try again) / loading; always labelled "AI-generated" |

### 4.3 Layout (`components/layout/`)

`AppShell` (sidebar + top bar + content), `Sidebar` (brand, nav, signed-in
doctor, Sign out with label), `TopBar` (page title), `Breadcrumbs`,
`PageHeader` (title, count, actions), `AuthLayout` (form card over the
owner's illustration from 1024px, plain card on the tint below; sign-in,
error, reset password, link sent, update password; plan §3 decision 31).

### 4.4 Feature components

Built from the shared components; they live in the feature's `components/`.

| Component | Feature | Notes |
|---|---|---|
| `PatientHeaderCard` | patient-detail | avatar, name, DOB · phone, "Patient profile" button (opens `SidePanel` with `ListRow`s); on every detail screen |
| `TissueHistoryList` | patient-detail (Progress) | one `TissueCompositionBar` per check with date and area, one `TissueLegend` |
| `TissueMapTimeline` | patient-detail (Progress) | grid of `WoundThumbnail` tissue maps + date + area, with `TissueLegend`. No app equivalent (FR_DSH_03 shows bars there) |
| `NoteComposer` | patient-detail (Notes) | `TextField` multiline + Save / Cancel + "Signed by Dr. <name>" |
| `MeetLinkCard` | appointments | Meet link, Join video call, Copy |
| `CalendarSyncError` | appointments | shown only when `list-clinic-events` fails; no "synced" indicator in v1 |

### 4.5 Rule before creating a component

Check `components/` first and extend with a variant rather than adding a
near-duplicate. A component used by one feature only stays in that feature's
`components/` folder until a second feature needs it. **Exception:** domain
components that mirror Flutter are shared even if one feature uses them
(everything in `components/wound/`).

---

## 5. Data flow (one example)

Checks tab, opening a patient's check:

1. `app/(dashboard)/patients/[patientId]/page.tsx` (server) checks the
   session, reads `tab` and `site` from the URL, renders
   `<PatientDetail patientId site tab />`.
2. `features/patient-detail/components/ChecksTab.tsx` (client) calls
   `useChecks(patientId, site)` and `useLiveChecks(patientId)`.
3. `useChecks` → `queries.ts` → `data/checks.ts#listChecks()` → Supabase →
   Zod-parsed `Check[]`.
4. `lib/measurement` computes each check's area, delta and the site's trend.
5. `ChecksTab` passes plain values to `CheckListRow`, `WoundImageFrame`,
   `MetricValue`, `TissueCompositionBar`.
6. A new `wounds` row arrives on the realtime channel → `useLiveChecks`
   invalidates `checkKeys.list(patientId)`; the list refetches and the new
   check appears in place, while the selected check stays selected. A
   `Toast` says "New check · View"; View selects the new check.

---

## 6. Errors, loading and copy

- Each repository throws typed errors (`NotSignedIn`, `NotAllowed`,
  `NotFound`, `Network`, `Unexpected`); hooks map them to copy in the
  feature's `copy.ts`. Same tone as the app: what happened + what to do,
  e.g. "Couldn't load patients. Check your connection and try again."
- Route-level `error.tsx` and `loading.tsx` for every dashboard route.
- Forms validate with Zod on submit and on blur; errors under the field
  with an icon.

---

## 7. Testing

| Level | Tool | What |
|---|---|---|
| Unit | Vitest | `lib/measurement` (same cases as the Flutter tests, plus the §13 scenarios, which must match exactly), `lib/format`, repository row parsing |
| Component | Vitest + Testing Library | every shared component's variants and states (loading, empty, error, long text, missing data) |
| End to end | Playwright | one spec per requirement group, test names start with the ID (`FR_PAT_02 search by name`) |
| Access | script against **local Supabase** | the RLS checks in the backend plan §8.1 |

A pull request is done when: lint and type-check pass, tests pass, new
shared components are in the gallery, no arbitrary Tailwind values, and the
requirement IDs it covers are listed.

**Environments.** Unit, component and most Playwright specs run on sample
data (`DATA_SOURCE=sample`, sample signed-in doctor). Auth and access tests
run against a **local Supabase** (`supabase start`) with the SQL from plan §4
applied and its built-in mail catcher for reset emails, **never the hosted
project**. Prerequisites: Docker running and the Supabase CLI.

**Banned-text scan** (one Playwright spec over every page and state): the
text "MRN", "UMMC", "Healing trend", "Completed", "Default Wound" and
"HealingVision" never appears.

### 7.1 Requirement-to-test map

21 Nov 2026, against the requirement texts in report §5.3.2 (29 doctor
requirements) and §5.4 (NFRs). Scenarios: S1–S8 (§13); A1 today / tomorrow
rows ("Confirmed"), A2 video call with Meet link, A3 past rows, one
"Confirmed" and one "Cancelled", A4 event only in Google Calendar (name =
event title, status "Added in Google Calendar"), A5 row whose calendar event is missing, A6 calendar call
fails; N1 note by Dr. Aria edited by Dr. Ben, N2 note author without a
display name, N3 recommendation none / safety-blocked / failed; E empty and
error states.

| ID | Requirement (report §5.3.2, short) | Test | What it checks | Data |
|---|---|---|---|---|
| FR_DAU_01 | Log in with registered email and password | Playwright, local Supabase | a doctor's email + password signs in | test doctor |
| FR_DAU_02 | Go to patient management after login | Playwright, local Supabase | lands on `/patients` | test doctor |
| FR_DAU_03 | Error message on incorrect credentials | Playwright, local Supabase | wrong password and unknown email both show "Incorrect email or password" under the field; no session | test doctor |
| FR_DAU_04 | Reset password by submitting registered email | Playwright, local Supabase + mail catcher | "Check your email"; the reset email arrives | test doctor |
| FR_DAU_05 | Log out, ending the session | Playwright, local Supabase | "Sign out" returns to sign-in; Back and `/patients` don't reopen the dashboard | test doctor |
| FR_PAT_01 | Roster of all patients in the clinic | unit + Playwright | every sample patient listed (doctors excluded); area, trend and note chip match §13 | S1–S8 |
| FR_PAT_02 | Search patients by name | Playwright | filters by name; no-match text names no MRN; Clear search | sample patients |
| FR_PAT_03 | Patient profile with personal and clinic details | Playwright + component | side panel shows personal details and clinic name / address; missing fields hide their line | patient with missing fields |
| FR_PAT_04 | Empty state when the clinic has no patients | Playwright | "No patients yet" message | E (empty) |
| FR_WMO_01 | Complete wound record history of a patient | Playwright | every check of the patient listed, newest first, per wound site | S1, S6 |
| FR_WMO_02 | Thumbnails, upload dates and wound sizes per record | component + unit (§13) | `CheckListRow` thumbnail, date and area ("approx." for box, px² without scale) | S1, S7, S8 |
| FR_WMO_03 | Record details incl. overlay image and wound area | component + Playwright | Outline view and area + delta ("−1.6 cm² since 13 Nov"); no delta across a method change | S1, S6 |
| FR_WMO_04 | Tissue classification image when available | component + Playwright | Tissue map view; disabled with a message when there is none | S1, S8 |
| FR_WMO_05 | Records update in real time on a new upload | Playwright | "Fire live event" → the new check appears in the list within 5 s, no reload; Toast "New check · View"; the selected check stays selected | dev button |
| FR_HEA_01 | Wound area progress chart over time | component + unit (§13) | `WoundSizeChart` points equal the shown areas; one-point state | S1, S4 |
| FR_HEA_02 | Tissue analysis timeline of tissue images, chronological | component + Playwright | `TissueMapTimeline` oldest → newest with legend; checks without a tissue image marked | S1, S8 |
| FR_HEA_03 | Healing status summary based on area trend | unit (§13, exact) + component | `AreaTrendBadge` label and "Change since <date>" ("—" without a real trend). For the report: healing status summary = trend label + Change since <date> | S1–S7 |
| FR_HEA_04 | Filter progress data by wound type | Playwright | wound site chips switch chart, timeline and summary; "Unnamed wound" for "Default Wound" | S1 + S5 (one patient, two sites) |
| FR_HEA_05 | Progress updates in real time on a new upload | Playwright | the new chart point and timeline item appear within 5 s, no reload; open side panel stays open | dev button |
| FR_REC_01 | AI dressing recommendation for the latest record | component + Playwright | categories and reason for the latest check; none / safety-blocked / failed states | N3 |
| FR_REC_02 | AI disclaimer on the recommendation | component | the disclaimer shows wherever a recommendation shows (ready); none, blocked, failed and loading show no recommendation and no disclaimer; every state is labelled "AI-generated" | N3 |
| FR_REC_03 | Write a clinical note | Playwright + access, local Supabase | save → Toast, review chip flips; a live update while typing keeps the text; a patient can't insert a note | N1; plan §8.1 |
| FR_REC_04 | Note saved and visible on the patient's dashboard and analysis screen | access + Flutter tests | patient reads own notes only; `DoctorNoteCard` on the wound detail's Progress tab (`DashboardScreen`) and Latest tab (`AnalysisResultsScreen`), plan §7 | patient app |
| FR_REC_05 | Edit a previously written note | Playwright + access, local Supabase | "Edited by Dr. Ben"; `updated_by` stamped; author unchanged | N1, N2 |
| FR_DAP_01 | All clinic patients' appointments | Playwright | every sample appointment listed | A1–A3 |
| FR_DAP_02 | Name, date, time and status per entry | Playwright | every row shows all four; chips "Confirmed" / "Cancelled" on both tabs; calendar-only row: event title + "Added in Google Calendar"; never "Booked" or "Completed" | A1–A4 |
| FR_DAP_03 | Upcoming vs past distinguished | Playwright | Upcoming / Past tabs split by the Malaysia calendar day of the injected `now`: today and later in Upcoming (an earlier slot today included), earlier days in Past; cancelled entries never in Upcoming, they show in Past once their day has passed (plan §3 decisions 38, 41) | A1, A3 |
| FR_DAP_04 | Patient changes reflected in real time | Playwright | a sample change appears in place within 5 s, no reload; open detail panel stays open; Toast | dev button |
| FR_DAP_05 | Synced Google Calendar data for the clinic | unit + Playwright + access, local Supabase | merge ("Added in Google Calendar", "Not found in Google Calendar"); error state; a patient's call gets 403 | A4–A6 |
| NFR-02 | Safari and Chrome | Playwright | the whole suite runs on Chromium and WebKit | — |
| NFR-03 | Descriptive error within 3 s | Playwright | each error state (E, A6, wrong password) shows its message within 3 s | E, A6 |

**Tests with no requirement** (kept as safeguards; listed so the report can
cite them as security / quality checks, not FRs): non-doctor accounts are
signed out (plan §5.1); signed-out access to `/patients` redirects;
update-password page after the reset link; roster note-status chip; tissue
composition bars and "+35 pts"; T.I.M.E. values on Notes; loading states;
the banned-text scan; every access check in plan §8.1.

**Not tested here:** NFR-01 (SUS > 72 and survey: manual user study);
NFR-04 (Flutter BLoC structure: patient app only; the website's equivalent
is the layering in §2.1).

**Requirement conflicts** (closed 21 Nov, plan §3 item 28): FR_DAP_02 →
the stored status always shows; real time → updates in place with a Toast;
FR_REC_04 → the two wound-detail tabs; FR_HEA_03 → wording only (row above).

Cross-cutting: the banned-text scan above, lint against arbitrary Tailwind
values, and every access check in plan §8.1 (local Supabase).

---

## 8. Dev gallery

`app/dev/gallery/page.dev.tsx` shows every shared component with all
variants and states, using sample data that lives only in `app/dev/`;
`app/dev/page.dev.tsx` redirects to it and `app/dev/auth/page.dev.tsx`
previews the four auth states full-page. Dev pages are named `page.dev.tsx`:
`next.config.ts` adds `dev.tsx` to `pageExtensions` only for the dev server,
so production builds don't compile, list or serve `/dev` (a test fails if a
plain `page.tsx` appears under `app/dev`; e2e checks the production 404).
Each page also calls `notFound()` outside development as a second guard.
The home page links to the gallery only in development; the dashboard never
does. (Same idea as the patient app's component gallery.)

---

## 9. Build order

1. Repo setup: Next.js, TypeScript strict, Tailwind with tokens, lint rules,
   Vitest, Playwright, `cn()`.
2. `lib/measurement` and `lib/format`, ported with tests.
3. Shared components (§4) and the gallery.
4. Screens on sample data behind the `data/` interfaces: auth, Patients,
   patient detail (Checks, Progress, Notes), Appointments.
5. Backend (plan §4, §6): SQL applied, test doctor account, `list-clinic-events`.
6. Swap sample data for Supabase repositories; realtime hooks.
7. Access checks, Playwright specs, requirement test sheet.

---

## 10. v1 scope

- Patients: search by name only. No roster filter ("Filter: Active Clinic
  Roster" is not built). No patient ID or MRN anywhere.
- Patient detail tabs are **Checks / Progress / Notes**; every detail screen
  has the "Patient profile" button (never a "View only" badge).
- Appointments: Upcoming / Past only. No search, no filter, no booking, no
  Reschedule / Cancel. "Reason for visit / Clinical notes" hidden.
- Appointment status: every row shows the stored status as a chip:
  "Confirmed" (`confirmed`) or "Cancelled" (`cancelled`). Cancelled rows
  are never in Upcoming; they show in Past once their day has passed (plan
  §3 decision 41).
  Calendar-only entries show the event title as the name and "Added in
  Google Calendar" as the status. Never "Booked" or "Completed": the
  database can't know whether a visit happened.
- Google Calendar sync appears only as an error state (`CalendarSyncError`);
  no "Synced · Updated 2 min ago" indicator. The per-row "Not found in
  Google Calendar" chip stays (plan §6).

## 11. Known Stitch deviations: build follows the rules, not Stitch

Found in the 20 Nov 2026 review. Screens are named as on the Stitch canvas.
On 20 Nov the 15 old-theme screens were re-themed to "VerdaSense Patient App
Tokens" (new source screen IDs, same canvas positions). A re-download showed
the visible text unchanged on all 15, but the re-theme is **partial**: body-sm
and label-md went to 14px, while `primary` stays `#004ac6`, `label-sm` stays
11px, and `tertiary` changed from teal `#006058` to orange `#943700` (Note
Saved toast icon and border, Appointments sync icons). The three content
edits below were reported done by Stitch but are **not** in the served HTML;
the owner makes them in the Stitch UI. No further MCP edits or re-themes.
Re-check each screen before building it, as CLAUDE.md requires.

| Screen | In Stitch | Build does | Stitch status |
|---|---|---|---|
| Patients – Search No Matches | "search by Medical Record Number (MRN)" | name search only, no MRN | open (edit reported, not in HTML) |
| Appointments – Empty State | "New Appointment" button | no booking | open (edit reported, not in HTML) |
| Appointments (Upcoming) | panel shows "Clinical Context & Notes" | hidden in v1 | open (edit reported, not in HTML) |
| Patients – Real-time Update Toast | trend "Decreasing / Stable / Increasing", header "Healing Trend" | `AreaTrendBadge` labels, header "Wound size trend" | open |
| Patients – Loading State | header "Healing Trend" | "Wound size trend" | open |
| Patient Detail – Progress Tab (Head Wound) | "Healing trend", "Not enough data", "Requires at least 2 records…", "Trend appears after 2 or more records" | "Wound size trend", "Not enough checks yet", no rule numbers | open |
| Patient Detail – Progress Tab | "Based on the last 3 checks" | dropped | open |
| Patient Detail – Progress Tab | "Total reduction 33.3%", "↓ 33.3% overall" | "Change since <date>" (`changeSinceBaseline` + `formatChangeSince`, §2.4) | open |
| Patient Detail – Progress Tab | "Granulation increased by +35% since baseline" | "+35 pts" (`formatTissueChange`) | open |
| Patient Detail – Progress Tab (Head Wound) | percentages inside bar segments | `TissueCompositionBar` (no text inside) + `TissueLegend` with % | open |
| Progress Tab, Progress Tab (Head Wound) | slough legend dot without `#A16207` edge; slough % in `#d97706` | `TissueLegend`, tissue tokens only | open |
| Progress Tab, Progress Tab (Head Wound) | tissue-map timeline without a legend | `TissueMapTimeline` includes `TissueLegend` | open |
| Notes Tab, Note Saved | granulation dot `rose-500` | tissue token `#DC2626` + label | open |
| Patient Detail – Wing Teng | "Granulation 65%" in success green | `tissueSummary` in neutral text | open |
| Patients – Real-time Update Toast | live update as an inline pill in the header | in-place update + `Toast` with View (§2.9) | open |
| Patient Detail – Progress Tab | live update as an `InfoBanner` above the content | in-place update + `Toast` with View (§2.9) | open |
| Wing Teng, No Tissue Result, Progress ×2, Notes Tab | tab "Records" | "Checks" | open |
| Progress Tab (Head Wound) | "View only" badge | "Patient profile" button | open |
| Note Saved | no "Patient profile" button | "Patient profile" button | open |
| Notes Tab | 23 Sep note repeats its area line and has no "Dr. Saw" | `DoctorNoteCard` from data | open |
| Patients (all states) | "Filter: Active Clinic Roster" | not built (§10) | open |
| Appointments, Appointments – Empty State | appointment search and Filter | not built (§10) | open |
| Appointments, Appointments – Past | "Synced with Google Calendar · Updated 2 min ago", panel "Synced" card | error state only (§10) | open |
| Patient Detail – Wing Teng | review chips 11px | tokens (captions ≥ 12px) | open |
| Wing Teng header, Clinician Sign-in (error), Link Sent, Notes profile panel | "UMMC", `dr.saw@ummc.edu.my`, "Universiti Malaya Medical Centre" | data only; sample data uses neutral demo values | open |
| Appointments – Past | "Completed" chip on confirmed past rows | "Confirmed" (§10) | open |
| Appointments (Upcoming), Appointments – Past | "Booked" chip | "Confirmed" (§10) | open |
| all 15 re-themed screens | `tertiary` changed to orange `#943700` by the re-theme (Note Saved toast icon and border, Appointments sync icons) | tokens only; no orange | open |
| all 15 re-themed screens | `primary` still `#004ac6`; `label-sm` still 11px | `#2563EB`; captions ≥ 12px | open |
| Appointments vs Past / patient header | phone formats differ; "Video call" vs "Teleconsultation" | `lib/format` and one label set from data | open |
| Patient Detail (all tabs) | selected wound-site chip shows a dot (Wing Teng: tonal fill + dot) | `ChipGroup`: filled primary + semibold, no dot (plan §3 decision 30) | owner decision |
| Clinician Sign-in (+ error), Clinician Password Reset, Password Reset – Link Sent | illustration panel in the card's left column from md | built `AuthLayout`: owner's illustration fills the whole 896px card from 1024px, form on its white side; below 1024px a one-column card on the tint (plan §3 decision 31) | owner decision |
| Notes Tab, Note Saved, No AI Recommendation | the three screens disagree: "Submitting will attach this note…", a short composer on No AI Recommendation, a different header on Note Saved ("1 note recorded for this photo", "Attached to wound check: …") | "Saving attaches this note to the <date> check." (matches "Save note"); one composer in every state; one `ClinicalNoteCard` header ("1 note per check" + check-photo strip), Edit top right when saved | owner decision |
| Every dashboard screen (sidebar) | "Sign out" to the right of the doctor's name and specialty | "Sign out" on its own line below the name and specialty (long names no longer squeezed) | owner decision, 23 Nov 2026 |

## 12. Hidden Stitch screens: ignore

Hidden on the canvas, not deleted. Never build from them:
Patients – Real-time Update Toast (`0410fb5b`), Patient Wound Tracking
Dashboard (`139229a4`), Book Appointment (`46130889`), Book Appointment
(`8f363457`), Patient Detail – Wing Teng (`7c1e0c41`), Appointments
(`97f5a972`), Clinician Password Reset (`ce259880`), Patients (`d40137be`),
Appointments – Loading State (`ed48aedc`), image.png ×2, logo.png.
Also ignore the 15 pre-re-theme source screens that the canvas no longer
points to.

## 13. Measurement scenarios (shared fixtures)

These scenarios are the sample data's wounds **and** the unit-test fixtures
for the `lib/measurement` port. Expected values were produced on 20 Nov 2026
by running the patient app's own code (`groupWoundSites`, `measuredAreaTrend`,
`formatArea`, `formatSignedArea` in `~/VerdaSense`) with `now` pinned to
20 Nov 2026 09:00 MYT and a scale of 40 px/cm (1 cm² = 1,600 px²); boxes are
1.3× the mask area. "Change since" uses the §2.4 definition built from the
app's `areaPointOf` (no Flutter equivalent yet), shown only with a real
trend label. The TS port must reproduce every cell exactly.

The sample data uses these scenarios on per-patient shifted timelines
(`PATIENT_SHIFT_DAYS` in `data/sample/rows.ts`, 0–31 days) so the roster
shows varied dates; `tests/fixtures` keep the unshifted timelines; all
outputs are identical except the since dates, which move by the same days
(`tests/sampleScenarios.test.ts`). Owner approved 22 Nov 2026.

| Scenario (days before now: area) | Latest area | Delta (since) | Trend | Change since <date> |
|---|---|---|---|---|
| S1 steady healing, mask: 35:25.2, 28:23.8, 21:22.1, 14:20.5, 7:18.4, 0:16.8 | 16.8 cm² | −1.6 cm² (since 13 Nov) | Getting smaller | since 16 Oct: ↓ 33.3% smaller |
| S2 getting larger, mask: 21:9.0, 14:9.4, 7:10.1, 0:11.2 | 11.2 cm² | +1.1 cm² (since 13 Nov) | Getting larger | since 30 Oct: ↑ 24.4% larger |
| S3a no clear change (main rule), mask: 21:14.7, 14:14.5, 7:14.4, 0:14.2 | 14.2 cm² | −0.2 cm² (since 13 Nov) | No clear change | since 30 Oct: ↓ 3.4% smaller |
| S3b no clear change (fallback zigzag), mask: 30:14.7, 12:13.0, 0:14.9 | 14.9 cm² | +1.9 cm² (since 8 Nov) | No clear change | since 21 Oct: ↑ 1.4% larger |
| S4 one check, mask: 0:4.2 | 4.2 cm² | — | Not enough checks yet | — |
| S5 "Default Wound" (shown "Unnamed wound"), mask: 7:6.4, 0:6.0 | 6.0 cm² | −0.4 cm² (since 13 Nov) | Not enough checks yet | — |
| S6 method change, box: 42:40.0, 35:38.0; mask: 21:30.0, 14:28.5, 7:27.0, 0:25.5 | 25.5 cm² | −1.5 cm² (since 13 Nov) | Getting smaller | since 30 Oct: ↓ 15.0% smaller |
| S7 latest without a scale, mask: 21:6.2, 14:6.0; 0: 5.5 uncalibrated | approx. 11,440 px² | — | Not enough checks yet | — |
| S8 latest without tissue, mask: 21:11.5, 14:11.0; box: 0:13.0 | approx. 13.0 cm² | — | Not enough checks yet | — |

S6: the baseline is 30 Oct, the first outline check, not 9 Oct.
S8: the latest check has no AI outline, so its area falls back to the
bounding box ("approx."); box and outline values are never compared, so it
has no delta, and its "latest run" is that one box check, so there are not
enough checks for a trend.
**Known limitation:** a single box-only check resets that wound's trend
(and hides "Change since"), matching the Flutter app's rule 1b.
