# VerdaSense

**A mobile app that lets patients track a chronic wound at home with AI, with a doctor reviewing every result.**

My final year project using Flutter, Supabase and Computer vision.

<img width="100" alt="healingVision_icon" src="https://github.com/user-attachments/assets/2c5fba7a-6a33-4b76-abce-74067e16062d" />

Send me an email if you would like to test my app on testflight @ leiwingteng@gmail.com ^^

---

## The problem

Patients with chronic wounds, such as diabetic foot ulcers and pressure injuries, often have to
travel to a clinic just so someone can look at the wound and judge whether it is healing.
Between visits nobody measures it, and "it looks a bit better" is not a measurement.

## What VerdaSense does

1. **Measure.** The patient photographs the wound next to a reference object. The app works out
   the scale, so the wound's area is reported in cm² and not in pixels.
2. **Analyse.** An RAG AI model outlines the wound and classifies its tissue into granulation,
   slough and necrotic. The app pre-fills a clinical **T.I.M.E.** assessment (Tissue,
   Infection, Moisture, Edge), and the patient confirms each field.
3. **Track.** Every check is saved. The app shows the area over time and compares any two
   checks. Fixed, tested rules decide whether the wound is *getting smaller*, showing *no
   clear change* or *getting larger*.
4. **Review.** Doctors see each check on a companion website, **VerdaSense Clinic**, and write
   a note. The note appears in the patient's app within seconds.
5. **Book.** Patients book, reschedule and cancel clinic appointments. These sync to the
   clinic's Google Calendar.

> VerdaSense is a research prototype, not a medical device. The AI's output is always marked
> as needing a clinician's review.


## Architecture

```
                 ┌──────────────────────────┐
                 │   VerdaSense (Flutter)   │  patient app — this repo
                 └────────────┬─────────────┘
       ┌──────────────────────┼────────────────────────────┐
       ▼                      ▼                            ▼
┌──────────────┐   ┌──────────────────────┐   ┌────────────────────────┐
│   Supabase   │   │ CV service           │   │ Research backend       │
│ Auth         │   │ (Hugging Face Space) │   │ (optional)             │
│ Postgres+RLS │   │ detect → segment →   │   │ evidence retrieval,    │
│ Storage      │   │ classify tissue      │   │ dressing suggestions   │
│ Edge Funcs ──┼─► Google Calendar        │   └────────────────────────┘
└──────▲───────┘   └──────────────────────┘
       │
┌──────┴───────────────────┐
│ VerdaSense Clinic (web)  │  doctor website — Next.js
└──────────────────────────┘
```

The app and the doctor website are both clients of the same Supabase project and never call
each other.

**Inside the app:** BLoC state management. The data layer is split into repository packages
(`user`, `home`, `wound`, `appointment`). The shared widgets are presentational only: they
take plain values and callbacks and never touch data or the network. All widgets are built
from one set of design tokens, and a debug-only gallery shows every one of them in every
state.

**Accessibility:** the app is tested at the largest system text size and with VoiceOver. Body
text is at least 14 px, and status is never shown by colour alone.

| Layer | Tech |
|---|---|
| Mobile | Flutter (Dart 3.9), `flutter_bloc`, `fl_chart` |
| Backend | Supabase: Auth, Postgres + RLS, Storage, Edge Functions (Deno/TypeScript) |
| AI | Wound detection, segmentation and tissue classification on Hugging Face Spaces |
| Doctor website | Next.js, TypeScript, Vitest, Playwright |
| Design | Google Stitch design system, Inter typeface |

---

## Running it locally

<details>
<summary>Setup instructions</summary>

**Prerequisites:** Flutter (stable, Dart `^3.9.2`), Xcode and/or Android Studio, and a Supabase
project.

```bash
git clone https://github.com/iwin10s/VerdaSense.git
cd VerdaSense
```

Create `.env` in the project root. It must exist or the build fails, and git ignores it.

```env
SUPABASE_URL=https://<project-id>.supabase.co
SUPABASE_KEY=<anon / publishable key>
# Optional
WOUND_SEGMENTATION_BASE_URL=      # legacy segmentation Space
VERDASENSE_CV_API_BASE_URL=       # unified CV API; unset = legacy flow
VERDASENSE_RETRIEVAL_API_BASE_URL= # evidence and recommendations; unset = hidden
```

```bash
flutter pub get
flutter run                               # the app
flutter run -t lib/dev/main_gallery.dart  # component gallery (debug only)
flutter analyze && flutter test           # checks
```

**Backend:** run the SQL files in `supabase/` by hand in the SQL editor: preflight, then the
change, then verification. Deploy the Edge Functions with
`supabase functions deploy <get-slots|book-slot|reschedule-slot|cancel-slot>` and set the
Google Calendar credentials as function secrets.

**SQL tests:** see the header of each file in `supabase/test/` for the PGlite command.

**Troubleshooting:** if analysis is slow at first, the Hugging Face Space is waking up. If you
get dependency errors, run `flutter clean && flutter pub get`.

</details>

## Repository guide

| Path | What's there |
|---|---|
| `lib/screens/` | One folder per feature (upload, analysis, comparison, appointment, …) |
| `lib/measurement/` | Pure-Dart measurement maths and trend rules |
| `lib/components/`, `lib/theme/` | Shared widgets and design tokens |
| `packages/*_repository` | Data layer: Supabase, CV and research clients |
| `supabase/` | Migrations, RLS policies, Edge Functions, SQL tests |
| `design/architecture.md` | Full architecture and data flows |
| `docs/` | API contracts for the CV and research backends |
