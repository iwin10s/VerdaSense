# VerdaSense Clinic: architecture and codebase principles

Draft, 20 Nov 2026. The website for doctors (Stitch project "VerdaSense
Clinical Wound Dashboard"). This file moves to the website repo as
`ARCHITECTURE.md` when the repo is created; the backend plan is
`design/doctor_dashboard_plan.md`.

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
  in the dev gallery (§8) and tests;
- render sensibly when optional data is missing (§2.6).

Feature components (`features/<feature>/components/`) may use the feature's
hooks, but still pass plain values down to shared components.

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

### 2.5 Design tokens only

- Colours, type sizes, radii and spacing come from `styles/tokens.ts`,
  which feeds `tailwind.config.ts`. Values match the patient app's
  `lib/theme/` (canvas `#F7FAFF`, primary `#2563EB`, headings `#163B65`,
  tissue red/yellow/near-black, 12px card radius…).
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

---

## 3. Folder structure

```
verdasense-clinic/
├─ app/
│  ├─ (auth)/
│  │  ├─ sign-in/page.tsx
│  │  ├─ reset-password/page.tsx
│  │  └─ update-password/page.tsx        # link from the reset email
│  ├─ (dashboard)/
│  │  ├─ layout.tsx                       # AppShell: sidebar + top bar
│  │  ├─ patients/page.tsx
│  │  ├─ patients/[patientId]/page.tsx    # ?tab=records|progress|notes&site=…
│  │  └─ appointments/page.tsx            # ?view=upcoming|past
│  ├─ dev/gallery/page.tsx                # dev only (§8)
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
│  │  ├─ components/                      # RecordsTab, ProgressTab, NotesTab…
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
| `StateView` | StateView | loading / empty / error; inline or full page; optional action |
| `SectionHeader` | SectionHeader | title, overline; trailing text or action |
| `Tabs` | SegmentedControl | underline tabs (patient detail), segmented (Upcoming / Past) |
| `ChipGroup` | SelectChip | single-select chips (wound sites) |
| `DataTable` | – | typed columns, row click, loading / empty slots, sticky header |
| `Pagination` | – | page, total, onChange; 40px targets |
| `Avatar` | AppAvatar | photo or initials; sm / md / lg |
| `Dialog` | AppDialog | confirm / info; focus trap |
| `SidePanel` | AppSheet | right-hand drawer (patient profile, appointment detail) |
| `Toast` | – | via one provider; success / info / error |
| `Skeleton` | – | row, card and chart shapes |
| `StatTile` | StatTile | label + value (+ caption) |

### 4.2 Wound displays (`components/wound/`)

| Component | App | Notes |
|---|---|---|
| `WoundImageFrame` | WoundImageFrame | views Photo / Outline / Tissue map; loading, missing, error; zoom action |
| `ImageViewer` | FullScreenImageViewer | full-screen zoom |
| `WoundThumbnail` | WoundThumbnail | sizes; loading / missing |
| `MetricValue` | MetricValue | "18.4 cm²", approximate "≈", missing "—" |
| `AreaDeltaChip` | AreaDeltaChip | "↓ 2.1 cm² since 7 Oct"; cm² / px² |
| `AreaTrendBadge` | AreaTrendBadge | Getting smaller / No clear change / Getting larger / Not enough checks yet |
| `TissueCompositionBar` | TissueCompositionBar | full / compact; not-available state; no text inside segments |
| `TissueLegend` | TissueLegend | with / without percentages |
| `WoundSizeChart` | WoundSizeChart | Recharts line; empty and one-point states; highlighted newest point |
| `CheckListRow` | CheckListRow | thumbnail, date, area, delta, review status |
| `ReviewChip` | ReviewChip | Awaiting review / Note added (+ "Dr. name") |
| `DoctorNoteCard` | DoctorNoteCard | text, author, edited by, date |
| `AiRecommendationCard` | (recommendation screen) | dressing categories, reason, sources, disclaimer; no-recommendation state |

### 4.3 Layout (`components/layout/`)

`AppShell` (sidebar + top bar + content), `Sidebar` (brand, nav, signed-in
doctor, Sign out with label), `TopBar` (page title), `Breadcrumbs`,
`PageHeader` (title, count, actions).

### 4.4 Rule before creating a component

Check `components/` first and extend with a variant rather than adding a
near-duplicate. A component used by one feature only stays in that feature's
`components/` folder until a second feature needs it.

---

## 5. Data flow (one example)

Records tab, opening a patient's check:

1. `app/(dashboard)/patients/[patientId]/page.tsx` (server) checks the
   session, reads `tab` and `site` from the URL, renders
   `<PatientDetail patientId site tab />`.
2. `features/patient-detail/components/RecordsTab.tsx` (client) calls
   `useChecks(patientId, site)` and `useLiveChecks(patientId)`.
3. `useChecks` → `queries.ts` → `data/checks.ts#listChecks()` → Supabase →
   Zod-parsed `Check[]`.
4. `lib/measurement` computes each check's area, delta and the site's trend.
5. `RecordsTab` passes plain values to `CheckListRow`, `WoundImageFrame`,
   `MetricValue`, `TissueCompositionBar`.
6. A new `wounds` row arrives on the realtime channel →
   `useLiveChecks` invalidates `checkKeys.list(patientId)` → the list
   refetches and a `Toast` says "New check from <date>".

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
| Unit | Vitest | `lib/measurement` (same cases as the Flutter tests), `lib/format`, repository row parsing |
| Component | Vitest + Testing Library | every shared component's variants and states (loading, empty, error, long text, missing data) |
| End to end | Playwright | one spec per requirement group, test names start with the ID (`FR_PAT_02 search by name`) |
| Access | script against a test project | the RLS checks in the backend plan §8.1 |

A pull request is done when: lint and type-check pass, tests pass, new
shared components are in the gallery, no arbitrary Tailwind values, and the
requirement IDs it covers are listed.

---

## 8. Dev gallery

`app/dev/gallery/page.tsx` shows every shared component with all variants
and states, using sample data that lives only in `app/dev/`. It returns
`notFound()` in production and is never linked from the dashboard. (Same
idea as the patient app's component gallery.)

---

## 9. Build order

1. Repo setup: Next.js, TypeScript strict, Tailwind with tokens, lint rules,
   Vitest, Playwright, `cn()`.
2. `lib/measurement` and `lib/format`, ported with tests.
3. Shared components (§4) and the gallery.
4. Screens on sample data behind the `data/` interfaces: auth, Patients,
   patient detail (Records, Progress, Notes), Appointments.
5. Backend (plan §4, §6): SQL applied, test doctor account, `list-clinic-events`.
6. Swap sample data for Supabase repositories; realtime hooks.
7. Access checks, Playwright specs, requirement test sheet.
