# Release checklist

Run before each release build. The first real-device test also counts as a release check.

## Measurement and upload
- [ ] **Portrait photo rotation (EXIF) test.** Run one portrait photo (EXIF orientation 6) with an off-centre wound through the real Space, via both the gallery path (simulator is fine) and the camera path (real device). The returned mask overlay must line up with the drawn box. Details in `design/backlog.md`. Also required before the upload-flow restyle. **Also confirm** the reference length (px) and the mask pixel count (`total_pixels`) are measured on the same image resolution and orientation, so the scale isn't systematically off (decision AN).
- [x] **T-a manual run** (Batch T-a, `78e91e9`). Stored areas on Dashboard and Wound history match pre-extraction values; calibration (reference line, scale pill, zoom/draw) and box drawing behave as before. **Must be done before Batch 6.** ✅ Passed 15 Nov 2026 (cm²; px² covered by unit tests only, see backlog).

## Security
- [ ] **Two-account RLS test** (`supabase/rls_test_plan.md`, all checks incl. sign-up trigger, edge functions and `cancel-slot`). **Must pass before merging `fix/rls` (or `redesign`, which contains it) into `phase2`.** RLS has been live in the database since 14 Nov 2026.
- [ ] **Restrict `GOOGLE_PLACES_API_KEY`** in Google Cloud to the iOS bundle ID and the Android package (it ships in the app via `.env`, so anyone can extract it).
- [x] **Batch 6 check history must land before release.** Since R3 the Wounds tab no longer lists every past check photo; Progress gets the check list in Batch 6 (decision AJ). ✅ Closed by the Progress — Wound size rebuild (decision AN): every past check is listed on Progress and opens on tap.
