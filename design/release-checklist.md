# Release checklist

Run before each release build. The first real-device test also counts as a release check.

## Tomorrow's to-do (18 Nov 2026)
In this order:
- [x] **Performance 6a: shell built 3× at launch; make Analysis/Dashboard starts idempotent; expect 4 streams.** Log auth state changes and AppShell create/dispose to find why the shell is built more than once, fix it, and make a repeated `AnalysisStarted` / `DashboardStarted` a no-op while already subscribed (reset on sign-out). Shell test: 4 `getWounds` calls at launch and after sign-out + sign-in. Re-run the perf script; expect 4 streams and 4 sign requests at launch. Plan first, no repository interface change.
- [x] **Profile restyle** (Stitch "Profile", fetched fresh; plan first). ✅ Built and checked on iPhone 17, 18 Nov 2026 (decision AT). Last screen before the upload flow.
- [ ] **iPhone SE at the largest text size + VoiceOver, whole app including Profile.** Covers the "Final full-flow test" items below (incl. 8c Home "Book one" above the bottom nav).
- [ ] **Privacy page + publish the Google OAuth app.** The OAuth item under Pending: GitHub Pages homepage + privacy notice (PDPA wording), Branding URLs, publish, new refresh token.
- [x] **Performance: image signing, step 1** (timing log + baseline). ✅ Done 17–18 Nov 2026; steps 2–5 committed in `8c644ee`.

## TestFlight (14 Dec 2026)
Decision: TestFlight instead of a public App Store release. Bundle ID `com.win10.verdasense` (iOS only; Android stays `com.bp.verdasense`, see backlog → Android cleanup). Done in code: bundle ID, iOS icons without alpha (`remove_alpha_ios`), `ITSAppUsesNonExemptEncryption = NO`; unsigned release build passes.
- [ ] Enrol in the Apple Developer Program (paid, approval can take 1–2 days).
- [ ] Xcode → Settings → Accounts: sign in; open `ios/Runner.xcworkspace` → Runner → Signing & Capabilities → pick the Team (Automatic signing).
- [ ] App Store Connect → Apps → + New App: iOS, name VerdaSense, bundle ID `com.win10.verdasense`, SKU e.g. `verdasense-ios`.
- [ ] `flutter build ipa --release` → upload `build/ios/ipa/*.ipa` with Transporter (or Xcode Organizer → Distribute → TestFlight). Bump the build number (`version: x.y.z+N`) for every upload.
- [ ] TestFlight → Internal Testing group → add testers (must be App Store Connect users; no beta review). External testers need Test Information + a beta review with a demo login.
- [ ] Before sharing: renew `GOOGLE_REFRESH_TOKEN` (expires 7 days in Testing mode), real `clinic_settings` row, two-account RLS test, wake the Hugging Face Space.

## Pending
- [ ] **Google OAuth is still in Testing → refresh token expires 7 days after issue.** Before demo: create public GitHub Pages site (homepage + privacy notice incl. PDPA wording about sharing patient email with Google Calendar), add URLs on Google Auth Platform → Branding, publish app, generate a new refresh token, update `GOOGLE_REFRESH_TOKEN`. Token last regenerated: 7 Dec 2026; Web client; clinic calendar = dedicated 'VerdaSense Clinic' calendar on leiwingteng for now, switch before demo.
- [ ] **Replace placeholder clinic_settings row with real clinic details; fix `location` on test appointments booked with the placeholder.** The row was set to "VerdaSense Demo Clinic" (Universiti Malaya address, phone +60 3-0000 0000, placeholder maps_url) on 17 Nov 2026 so 8b could deploy. `book-slot` copies the address into both `appointments.location` and the Google Calendar event, so fix both on test bookings. Swap it via the Part 2 upsert in `supabase/batch8b_appointments.sql`.

## Final full-flow test
Run the whole app end to end on iPhone SE (smallest screen) and a large iPhone, at normal and the largest accessibility text size.
- [ ] **Book → Go to Profile → save → Book again, with a phone-less account.** Book's banner shows "Go to Profile"; it closes Book and opens Edit profile on the Profile tab; after saving the phone, Book shows no banner and Confirm works (decision AT; covered by the shell test).
- [ ] **8c on SE at largest text: Home empty card "Book one" must scroll fully above the bottom nav.** Also on SE at largest text: Appointments cards (chip moves under the details, actions wrap, nothing clipped), the cancel dialog, and the Upcoming/Past empty and error states. 8c passed on iPhone 17 at normal text and in the gallery (17 Nov 2026); SE and largest text were deferred to here.

## Measurement and upload
- [ ] **Gallery HEIC photo → analysis succeeds** (real iPhone; pick a HEIC photo from Photos, run the whole upload flow). image_picker should hand over a full-size JPEG (decision AU); check the result and the outline line up.
- [ ] **Portrait photo rotation (EXIF) test.** Run one portrait photo (EXIF orientation 6) with an off-centre wound through the real Space, via both the gallery path (simulator is fine) and the camera path (real device). The returned mask overlay must line up with the drawn box. Details in `design/backlog.md`. Also required before the upload-flow restyle. **Also confirm** the reference length (px) and the mask pixel count (`total_pixels`) are measured on the same image resolution and orientation, so the scale isn't systematically off (decision AN). *Code check 18 Nov 2026 (decision AU): consistent — the file is uploaded unchanged, Flutter and Gradio 5.16 both apply EXIF orientation, and all three use the full-resolution upright pixels; the device run remains.*
- [ ] **Upload b2 — Analyse and errors (real iPhone, real Space).** Step 4 of 4 shows two indeterminate steps, "This can take up to a minute." and the AI caption; back (swipe) does nothing while analysing; success opens the wound's Latest tab with one new check. Errors show readable copy only: Wi-Fi off → "We couldn't reach the analysis service" → Wi-Fi on → Try again succeeds (one check saved); sleeping Space → "Analysis is taking too long" → Try again; a box on healthy skin → "We couldn't find a wound inside the box" → Redraw the box returns to Mark. Back to home works from every error.
- [ ] **Upload b2 — scale warning.** On a site whose newest check has a scale and an AI mask count, retake at the same distance but draw the reference line about half as long (same length entered): "Check the scale" appears after analysis. Redraw reference line → Set scale → draw correctly → saves with no second wait; Save anyway saves as drawn. A first check of a new site never warns.
- [x] **T-a manual run** (Batch T-a, `78e91e9`). Stored areas on Dashboard and Wound history match pre-extraction values; calibration (reference line, scale pill, zoom/draw) and box drawing behave as before. **Must be done before Batch 6.** ✅ Passed 15 Nov 2026 (cm²; px² covered by unit tests only, see backlog).

## Android (decision AV)
First install Android Studio with SDK 36, then `flutter build apk --debug` and `flutter build apk --release` (R8) must both succeed. The emulator camera is a virtual scene, so do the camera EXIF check on a real device.

| Run | Image | Device | Why |
|---|---|---|---|
| A | **API 26 (Android 8.0)** | Small phone, 720×1280 at 320dpi (360dp), 3-button nav | Minimum supported (FYP requirement); HEIC refused readably |
| B | API 30 (Android 11) | 480×800 at hdpi (**320dp**) | Package visibility (`<queries>`), smallest width |
| C | API 34 (Android 14) | Pixel 6, gesture nav | Mid version, nonlinear font scaling |
| D | API 36 (Android 16) | Pixel 9, **3-button nav**, then gesture nav | Latest, edge-to-edge, predictive back |
| E | API 36 | Pixel Tablet / Pixel Fold | Large screens (not optimised; orientation lock ignored) |

For each run:
- [ ] **Launch:** sign in, Home loads (network).
- [ ] **Gallery:** a JPEG → Set scale → Mark → result saved, area plausible. **HEIC and WebP:** on C/D the analysis succeeds and the photo is upright; on A, "This photo format isn't supported. Choose a JPEG photo."
- [ ] **Camera** (portrait): the outline lines up with the drawn box.
- [ ] **Rotation:** phones stay portrait. On E, rotate or resize on Mark with a box drawn → "The screen changed size; draw the box again." and the box is gone.
- [ ] **System back:** every upload step; during analysis (blocked); dialogs; Book/Reschedule submit.
- [ ] **Appointments:** Join call, Directions, Call clinic, and **Add to calendar** (with no invite; needs the `<queries>` entry on B–E).
- [ ] **Profile:** edit and save, change photo, sign out and in.
- [ ] **Password-reset link:** `adb shell am start -a android.intent.action.VIEW -d "io.supabase.verdasense://login-callback#…"` opens the app.
- [ ] **Largest font size:** no clipping; on A and D the Set scale button sits above the 3-button nav bar.

## Performance
- [ ] **Image signing performance.** Since storage went private, every image needs a signed link (one request each, plus an RLS check on `storage.objects`), and lists take seconds to appear. Diagnosis (16 Nov 2026, from reading `supabase_wounds_repo.dart`; not yet timed):
  - **Per-check sequential signing:** `getWounds()` signs 4 links per check (photo, outline, tissue map, mask) in parallel, but the checks one after another, so 24 checks = 24 round trips in a row before any list shows.
  - **Repeated per screen stream:** Home, Wounds, Analysis, Progress and each wound's Compare tab open their own `getWounds()` stream, and each re-signs everything (also on every refresh).
  - **Signing missing files:** older checks have no tissue map or mask, but their links are still requested and wait for a "not found" error.
  - **Comparison overlays signed one by one** in `getComparisons()`.
  - **Progress (17–18 Nov 2026):** steps 1–5 done (`8c644ee`): timing log (debug only, `lib/diagnostics/perf_log.dart`, removed in the cleanup step); lists sign photos only in one batch `createSignedUrls` request; `signLayers` signs the shown check (outline + tissue map), the two compared checks and the picker's outline check in one request each; missing files → null. Measured on iPhone 17, account A (24 checks), debug build:

    | Screen (warm) | Before | After |
    |---|---|---|
    | Home on launch | data 3.7 s · 384 sign requests | data 0.67 s · 4 requests (96 files) |
    | Wounds tab | 40 requests | data 0.14 s · 1 request |
    | Wound detail → Latest | 40 requests | first image 0.30 s · 1 request (2 files) |
    | Wound detail → Compare | data 3.6 s · 118 requests | data 0.12 s · 4 requests |

    | Screen (cold, after sign-in) | Before | After |
    |---|---|---|
    | Home | first image 0.5 s · 324 requests | data 0.26 s · 6 requests |
    | Wound detail → Latest | data 1.2 s · 56 requests | first image 0.52 s · 1 request |
    | Wound detail → Compare | data 2.2 s · 118 requests | data 0.48 s · 3 requests |
    | Home tab | data 1.24 s · 128 requests | data 0.10 s · 1 request |

    Latest's first image is ~0.2 s slower (one request to sign the outline and tissue map while the frame shows its spinner). **Still open:** the shell is built 2–3× at launch and Analysis/Dashboard start twice, so 10–12 wound streams open (6 after sign-in) where 4 would do → step 6a (to-do above). Step 6b (one shared stream) not needed: launch data is now under 1 s.
  - **6a done (18 Nov 2026, decision AS):** one shell per launch / sign-in; Analysis and Dashboard start once and are cleared on sign-out. Measured on the iPhone 17 simulator (debug): launch and each sign-in (A, B) show **one** "Launch (Home)" line and **4 sign requests** (Analysis, Dashboard, Home, Wounds), down from 2–3 shells and 10–12 wound streams; data in 0.19–0.31 s. (The trace shows "2 wound streams opened" because Analysis and Dashboard now subscribe from app_view just before the shell's trace starts.) 6b (one shared stream) not needed. Next: cleanup step (remove `lib/diagnostics/perf_log.dart` and its hooks).
  - **Planned order:** (1) temporary timing log (counts and ms only) → fix 1: sign all checks in parallel → fix 2: `createSignedUrls` batch (one request per image kind) → fix 3: sign the mask only when comparing, and skip known-missing files → fix 4: one shared wounds stream, **only if still needed**. Fixes 1–3 change only the implementation in `packages/wound_repository` (interface unchanged); still ask before touching it.
  - **Partly answered (16 Nov 2026):** `supabase/rls_test_plan.md` notes no table is in the realtime publication, so `.stream()` loads once and doesn't push updates; signing reruns per stream opened and per refresh, not on realtime events. Still confirm in the timing log. Original note: I said signing reruns on realtime updates, but realtime is documented as off (`app_shell.dart`, `upload_main_screen.dart`, inventory IA-6). `getWounds()` / `getComparisons()` use Supabase `.stream()`, which is realtime-backed. Check which screens actually subscribe and whether the stream emits again after the first load.

## Security
- [ ] **Two-account RLS test** (`supabase/rls_test_plan.md`, all checks incl. sign-up trigger, edge functions and `cancel-slot`). **Must pass before merging `fix/rls` (or `redesign`, which contains it) into `phase2`.** RLS has been live in the database since 14 Nov 2026.
- [ ] **Remove `GOOGLE_PLACES_API_KEY`** from `.env` and delete the key in Google Cloud (it ships in the app via `.env`, so anyone can extract it). No code uses it since the Profile restyle (decision AT); replaces the old "restrict the key" item. See backlog → Cleanup. *7 Dec 2026: already gone from `.env`; no `.env.example` exists, no code reads it, and `.env` was never committed. Left: delete the key in Google Cloud (older installed builds still carry it).*
- [x] **Batch 6 check history must land before release.** Since R3 the Wounds tab no longer lists every past check photo; Progress gets the check list in Batch 6 (decision AJ). ✅ Closed by the Progress — Wound size rebuild (decision AN): every past check is listed on Progress and opens on tap.
