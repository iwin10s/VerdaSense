# Enhancements backlog

## Wound detection false positives
- Normal skin (no wound) and a plain wall passed the 0.80 confidence cutoff; saved as "100% slough" (best_k = 1).
- Ideas: patient confirmation step ("Is this your wound?") after analysis; Space returns quality signals (mask-to-box ratio, contrast with surrounding skin, likely_wound flag); doctor review as final check.
- Raising the confidence cutoff won't fix it (wall scored 0.928).
- Case found in the Batch 0 simulator check (13 Nov 2026): a box drawn on **normal scalp** (no wound) produced a mask that exactly matched the box, which was then classified into tissue types.
  - So **mask area won't catch this kind of false positive**: mask area ≈ box area, and the size looks plausible.
  - A low mask-to-box ratio is therefore not a reliable "no wound" signal on its own. Detection needs other signals (patient confirmation, contrast with surrounding skin, a likely_wound flag, doctor review).

## Tissue classification
- Reference colours calibrated on 2 images only; build a labelled test set (5–10 images).
- Necrotic untested. No epithelial class (pale new skin labelled slough).
## Appointment type (online vs in-person)
- ~~No appointment-type field exists.~~ **Done:** `appointment_type` (`in_clinic` / `video`) added in 8b (decision AP); Meet links only for video; the Book screen chooses the type (8d, decision AR).

## Dressing guidance data source
- The Latest tab has a DressingGuidanceCard with three states: noGuidance / aiSuggestion / clinicApproved. There is no data source yet, so it always shows "Dressing guidance isn't available for this check yet."
- Needs: where suggestions come from (Space output or a rules table), a field on the wound record (e.g. `dressing_suggestion`), and clinic approval tied to doctor review. Touches the wound repository interface.

## Doctor review (human-in-the-loop)
- **Done (Stage 8, decision AW, 7 Dec 2026):** notes come from `doctor_notes` (written on the VerdaSense Clinic website); a check with a note shows "Reviewed · Dr. <author>" and the `DoctorNoteCard` on Latest and Progress; others "Awaiting review".
- Still true: the line "Measured by AI. Ask your clinic if you're unsure." stays, and the phrase "Your clinic reviews every check" must not appear (not every check is reviewed).

## Mask-area backfill for older checks
- Wound area now uses the mask (`total_pixels / pixelsPerCm²`) when `tissue_stats` exists and a scale is set; otherwise box area, labelled "approx.". Deltas and healing trend only compare checks measured the same way.
- Older checks have no `tissue_stats`, so a wound's history can mix methods.
- Before Batch 6: check (read-only) that masks exist in Supabase storage at `{userId}/segmentation_mask/{imageName}_mask.webp` and match the original image size.
- If they do: one-time admin backfill (dry run first) that counts mask pixels for old checks and stores them (e.g. a `mask_pixels` column or `tissue_stats.total_pixels`). Needs a schema/model decision and approval.

## Portrait photo rotation (EXIF) test
- **Item:** run one portrait photo (EXIF orientation 6) through the real Space and check the returned mask overlay lines up with the drawn box. Put the wound or test object off-centre, so a rotation error is visible.
- **How:**
  - Simulator, gallery path: AirDrop a portrait photo from an iPhone to the Mac, drag it into the simulator, then pick it with "Choose from gallery".
  - The camera path still needs a real device.
- **Deadline:** before the upload-flow restyle AND at the first real-device test, whichever comes first. Also listed in `design/release-checklist.md`.
- **Why it matters:**
  - The app shows the photo upright (Flutter applies EXIF rotation) and converts boxes in that orientation, but uploads the original file.
  - The Space code does no EXIF handling and relies on Gradio's `gr.Image` preprocessing, which is unverified.
  - If Gradio doesn't rotate, boxes on portrait photos land in the wrong place today, which affects the mask, area and tissue results.
- **If it fails:** upload an oriented re-encode from the app. That changes the upload flow, so it needs approval.
- **Result:** _not run yet_ (record date, device/simulator, path, and outcome here and in component_inventory.md §7c).

## Doctor display name
- The doctor-review feature needs an explicit **display-name field** for each doctor (e.g. `display_name`, such as "Tan Mei Ling" or "Nurul Aina"). The app only shows "Dr. " + that value.
- The app never derives a surname from a full name: Chinese names put the family name first, and Malay names have no surname.
- When no name is available, the UI hides the name line (ReviewChip shows just "Reviewed").

## Overlapping boxes in box area
- Box area sums `width × height` of every drawn box, so overlapping boxes count the overlap twice and inflate the area. Pinned as current behaviour in Batch T-a.
- Becomes moot once mask area is used (the Space unions masks, §7c). Otherwise it needs a union-of-rectangles area. It still affects checks that fall back to box area.

## Auth and accounts
- **`MyUser` isn't `Equatable`.** `AuthenticationBloc` decides "signed in" with `event.user != MyUser.empty`, which compares object identity: any new `MyUser` instance counts as signed in. This let sign-up enter AppShell without a session before the `setUserData` guard (`fix/rls`). Make `MyUser` `Equatable` (or check `userId.isNotEmpty`) when the auth flow is next touched.
- **Associated Domains for password saving.** iOS only offers "Save password?" with a `webcredentials:` entitlement; `ios/Runner` has none. Needs an apple-app-site-association file on a domain.
- **Email regex rejects long TLDs.** The sign-in / sign-up email regex ends in `{2,4}$`, so addresses like `…@clinic.health` fail validation.
- **Double navigation into AppShell.** Sign in and Create account call `pushAndRemoveUntil(AppShell)` while `app_view`'s `BlocBuilder` also switches to AppShell on `authenticated`. Kept as is; clean up in Batch IA.
- **Terminal sign-in check.** A password sign-in with curl (`/auth/v1/token`) returned "Invalid login credentials" for an account that signs in fine in the app. First check that `echo $URL` matches the app's `SUPABASE_URL`, and that the password has no character that breaks the shell quoting. Needed for the two-account RLS test (`supabase/rls_test_plan.md`).

## Database
- **Realtime: confirmed on (7 Dec 2026).** The hosted `pg_publication_tables` query for `supabase_realtime` lists `wounds`, `appointments` and `doctor_notes` (doctor-site migration 0004, applied 22 Nov 2026). The item below is out of date except for `wound_comparisons`, which is still not in the publication. Original note: **Realtime is not enabled.** No table is in the `supabase_realtime` publication, so the app's `.stream()` lists (wounds, comparisons, appointments) load once and never update live; new data appears only when the stream is re-created (e.g. restart). Decide whether to enable realtime (RLS applies to it) or switch to explicit re-fetches.
- **Revoke table-level INSERT and DELETE on `appointments` from `anon` and `authenticated`.** Both roles still hold them (seen 17 Nov 2026). No INSERT/DELETE policy exists, so RLS refuses them today, but the grants shouldn't be there: booking and cancelling go through `book-slot` / `cancel-slot` with the service role. Check what else still has the same leftover grants.
- **Owner columns are nullable.** `wounds.user_id` and `appointments.user_id` allow NULL (0 such rows on 15 Nov 2026). Under RLS a NULL-owner row is invisible to every app user. Make both `NOT NULL`.
- **Unused `wounds` columns (for T-c).** `granulation_pct`, `slough_pct`, `necrotic_pct`, `wound_area_cm2`, `wound_area_px`, `ime_results` exist but the app neither writes nor reads them (it uses `tissue_composition` and computes area). Decide in T-c whether to use them for mask area / tissue %, or drop them.
- **`users.clinic_name` and `users.clinic_phone`.** They exist and `MyUserEntity` reads them (and includes them in `toDocument`), but the upsert map in `setUserData` leaves them out, so the app never writes them. Check what sets them (dashboard? clinic autocomplete?) and where they're shown.

## Appointments
- **Ghost calendar events from before `cancel-slot`.** Until 14 Nov 2026 cancelling never saved and never deleted the Google Calendar event. Compare the clinic calendar with `select a.date, a.time, a.status, a.google_event_id, u.email from public.appointments a left join auth.users u on u.id = a.user_id order by a.date, a.time;` and delete events nobody needs. (Cancelling now goes through `cancel-slot`, which deletes the event.)
- ~~**History lists oldest first.**~~ **Done (8c, decision AQ):** Past is newest first. The repository orders by date ascending, so a recent cancellation is the last card in History. Show History newest first (Active can stay soonest first).
- ~~**Card row overflow.**~~ **Done (8c):** the old card is deleted; the new screen is tested at 320 / 360pt, text scale 2.0. `_infoChip`'s `Row` in `appointment_card.dart` (around line 410) overflowed by 94–107px at 393pt in a widget test (test fonts are wider; check on a device). Fix in the Appointments rebuild.
- ~~**Raw function errors in the UI.**~~ **Done (8c Appointments tab, 8d Book / Reschedule):** readable copy via `AppointmentFailure` and `BookingFailure`; raw text is never shown. When an edge function fails the app shows `FunctionException(status: …, details: …)` (e.g. "Error: FunctionException(…)"). Map function errors to friendly copy in the Appointments rebuild.

## Diagnostics and performance
- **Repository errors are invisible while testing.** Repositories log with `dart:developer` `log()`, which doesn't show in the `flutter run` console, so a failed request can look like nothing happened. Use `debugPrint` (or a logger that prints) in debug builds.
- **Image loading.** Each load creates 4 new signed URLs per wound check, one check after another (~88 round trips for 88 checks), and each URL has a new token, so the image cache never hits. Batch the signing (`createSignedUrls`) and cache images by storage path.
  - **The check view has no retry.** A check opened from Progress shows the overlay and tissue map from signed URLs loaded with the list (valid 7 days). If they expire while the list stays open, the images show as broken, with no way to reload them from the check view. Batch signing / signing on open should cover this (decision AN).
- ~~**Clear the image cache on sign-out.**~~ **Done (R2):** `clearCachedImages` runs via `AuthenticationBloc.onSignedOut` when a session ends. Cached wound photos (and the profile photo) stay on the device after signing out, which matters on shared phones. On sign-out, clear `cached_network_image`'s cache (`DefaultCacheManager().emptyCache()`) and Flutter's in-memory `imageCache`. Becomes more important once `WoundThumbnail.cacheKey` (decision AG) makes cached wound images last across sessions.
- **"Unnamed wound" everywhere.** Checks saved without a wound type are stored under `kDefaultWoundSite` ("Default Wound"). Home displays it as "Unnamed wound" via `woundSiteLabel` (decision AI, display only). The Wounds tab, wound detail title, Compare and Progress should use the same mapping when they are rebuilt (R3, Batches 6–7).
- **Simulator check still to do: Home error state (R2 test step 7).** Launch with Wi-Fi off: "Couldn't load your wounds" should show; turn Wi-Fi on and "Try again" loads the wounds. Covered by widget tests, not yet checked on a device.
- **Simulator check still to do: sign-out cache clearing (R2 test step 10).** With photos loaded, sign out and sign in as another account: no photos from the first account flash up; signing back into the first account shows a short spinner on thumbnails (cache was cleared). Covered by unit tests, not yet checked on a device.
- wound_sites.dart is shared by Home and Wounds but lives in screens/home; consider moving it to a shared location during Cleanup. The same applies to refresh_feedback.dart (pull-to-refresh wait and the "Couldn't refresh" SnackBar text), added in R3.
- The Upload screen overflows at 360pt with the test font; the 'New wound' app_shell test runs at 600pt until the Upload restyle fixes it, then move it back to 360pt.
- **T-a manual run passed (15 Nov 2026) for cm² only.** px² (uncalibrated) couldn't be checked by hand: the app requires a reference before boxes can be drawn, and the test account has no uncalibrated checks. px² relies on the pinned unit tests. If an uncalibrated check ever exists (older data or another account), compare its Wound history value in phase2 and redesign.
- **Repeated early upload errors don't show twice.** `UploadState` compares by value, so `_onSaved`'s early errors ("No image selected", the empty-box check) emitted twice in a row with the same message aren't a new state and the error dialog doesn't reappear. Unreachable today (the button is disabled without boxes); T-b's new check avoids it by running after the `saving` state. Fix when the Upload flow is restyled.
- **Reference line can't be drawn in widget tests.** A drag on Reference in Draw mode never reaches the line's pan callbacks in `flutter test` (the InteractiveViewer's own gesture wins there); drawing works on devices (T-a manual run). Tests cover the dialog directly instead (`LengthInputDialog`). Revisit with the Reference restyle if an end-to-end drawing test is wanted; no gesture change without approval (§7).
- **Real-phone check still to do: portrait photo outline (T-b test step 5).** After the redesign, on a real phone: save a check from a photo taken in portrait and confirm the outline on the result lines up with the wound. This confirms the Space applies EXIF orientation (`gr.Image(type="pil")`, gradio 5.16.0; not confirmed in its source). The app side is covered by the EXIF fixture test (decision AK).
  - **Also confirm** the reference length (pixels, Reference screen) and the mask pixel count (`total_pixels`, from the Space) are measured on the **same image resolution and orientation**, so the scale isn't systematically off (e.g. one on a rotated or resized copy). Simulator review, decision AN.
- The empty band around the photo on BoundingBox is invisible (same colour as the screen), so patients can draw outside the photo by accident. Clamping (T-b) makes this safe. In the Upload restyle, consider showing the photo bounds or limiting drawing to the photo. That's a §7 change and needs approval.
- **Store the photo width and height on new checks.** Today no image size is saved, so old boxes can't be fully clamped at display time and future checks on box geometry need the photo itself. Saving `image_width` / `image_height` at save time makes future clamping and checks possible (schema + repository change; ask first).
- **Consider storing the computed area at save time** (value, unit and source: mask or box), so the future doctor dashboard doesn't have to reimplement the area rules in `lib/measurement/`. Keep the app's rules as the single source and write their result with the check (schema + repository change; ask first). Note: the `wounds` table already has unused `wound_area_cm2` (double) and `wound_area_px` (bigint) columns (DB-0, T-c); reuse them or replace them, but decide first (a source column would still be needed). Other unused columns: `granulation_pct`, `slough_pct`, `necrotic_pct`, `ime_results`; consider dropping them during Cleanup, after a backup.
- **Final full-flow test: iPhone SE at the largest text size** for Compare (A / B slots, comparison result screen, Past comparisons) and the Latest / check view: nothing clipped or overlapping, every button reachable, rows readable. Widget tests cover 360pt at text scale 2.0 only; the largest iOS accessibility size is bigger.
- **Final full-flow test: VoiceOver pass** ("approximately" on box values, rows read once, "New wound" button). Not yet checked on a device (T-c step 6).
- **Stored-mask check (read-only), only if a mask backfill is ever wanted.** Confirm masks exist at `{userId}/segmentation_mask/{imageName}_mask.webp` for old checks and that each mask's size matches its photo. Gate item 4 was closed without it (T-c §4: no backfill).
- **Future features removed from Latest as placeholders (decision AO, C4):** AI dressing guidance (needs a data source, e.g. a rule table or a Space output; `DressingGuidanceCard` planned) and the doctor's note (needs doctor review; `DoctorNoteCard` is built, gallery only). Bring them back only with real data.
- ~~**Compare picker lists checks slowly.**~~ Fixed in 7c: `_availableForSite` now runs the overlay lookups in parallel (same result and order). Still one lookup per check; using the loaded `overlayUrl` instead would remove them.
- **Saved comparisons with neither check loaded.** Comparisons are matched to a wound through their checks' image names (the table has no site). If neither check is loaded (e.g. both deleted), the comparison can't be placed under any wound and doesn't show. Decide: show such rows under every wound, or in a separate full history list. Store the site on the comparison to remove the guesswork (needs a schema change; ask first).
- **PDPA / privacy notice for calendar invites (decision AP).** Booking sends the patient's sign-in email to Google Calendar as an event guest, and the event title carries the patient's name. Before release: privacy-notice wording at booking (what is shared, with whom (Google, the clinic), and why), checked against Malaysia's PDPA 2010 notice-and-choice principle; consider a neutral event title (e.g. "VerdaSense appointment") instead of the patient's name.
- **Orphaned appointment claims (decision AP, 8b).** `book-slot` claims the row before creating the Calendar event and removes the claim if Google fails, but a crash or timeout between the two (function killed, network drop) can leave a **confirmed row with no `google_event_id`**. It blocks the slot through the unique index, while `get-slots` (calendar only) still offers it, so the next patient gets "That time was just taken". Add a periodic check (e.g. a scheduled edge function or `pg_cron` job every 10 minutes) that finds `status = 'confirmed' and google_event_id is null and created_at < now() - interval '5 minutes'` and cancels or removes them, logging each one. Until then, the same query can be run by hand. Needs approval (new scheduled job).
- **`table_calendar` is now unused** (8d built the month grid in plain Flutter, decision AR). Remove it from `pubspec.yaml` in a dependency clean-up.
- **Load the signed-in user once in `SupabaseUsersRepo`** (package change, not in 6a). It loads in its constructor and again on Supabase's `initialSession` event, so launch emits the same user twice (each with a newly signed profile-photo link, so they don't compare equal). Since 6a (decision AS) only status changes act, so it's harmless, but it costs an extra profile query and photo signing per launch.
- **Cleanup: drop the clinic picker leftovers** (Profile restyle, decision AT; nothing deployed changed yet). `users.clinic_name` / `clinic_phone` are read into `MyUser` only and never written (the old picker's values were never saved); `users.clinic_location` is only written back unchanged by `setUserData`. Drop the three columns and the `clinicLocation` / `clinicName` / `clinicPhone` fields in `MyUser`, `MyUserEntity`, `ProfileState` / `ProfileUpdated` and `setUserData` together (one migration + one app change).
- **Cleanup: remove `GOOGLE_PLACES_API_KEY`.** Since the Profile restyle no code uses it (only the deleted `ClinicAutocompleteTextField` did). Remove it from `.env` and delete the key in Google Cloud (`.env` done by 7 Dec 2026; Google Cloud left). Replaces the release-checklist item "Restrict `GOOGLE_PLACES_API_KEY`".
- **Revoke leftover `anon` grants on `public.users`.** `anon` still holds table- and column-level SELECT / INSERT / UPDATE / DELETE (seen 18 Nov 2026); RLS has no `anon` policy, so they're refused today, but they shouldn't be there (same as the `appointments` item above).

## Android cleanup (decision AV, audit 18 Nov 2026)
- **Lists end under the nav bar:** scrolling screens with fixed bottom padding (Upload Step 1, analysis lists) end under the Android navigation bar until scrolled. Add the bottom inset to the list padding. Cosmetic, ~30 min.
- **Dependencies:** `flutter_secure_storage` is unused; `flutter_widget_from_html` pulls in webview, video and audio plugins (APK size). Remove or replace. ~30 min.
- **Namespace:** `namespace` and `MainActivity.kt`'s package are still `com.example.verdasense` (applicationId is `com.bp.verdasense`). Rename both together, moving the Kotlin file (keep the `verdasense/photo` channel). ~15 min.
- **Match the iOS bundle ID (optional, before any Play Store upload).** iOS became `com.win10.verdasense` for TestFlight (14 Dec 2026). To match it, change `applicationId` to `com.win10.verdasense` together with the Namespace item above (namespace + Kotlin package to the same ID). The `applicationId` is permanent once published on Google Play; existing installs then show up as a separate app (fresh install and login). Supabase, the Google Calendar functions and the `io.supabase.verdasense` reset link don't depend on it. Deferred: iOS TestFlight first.
