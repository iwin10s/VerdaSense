# Release checklist

Run before each release build. The first real-device test also counts as a release check.

## Measurement and upload
- [ ] **Portrait photo rotation (EXIF) test.** Run one portrait photo (EXIF orientation 6) with an off-centre wound through the real Space, via both the gallery path (simulator is fine) and the camera path (real device). The returned mask overlay must line up with the drawn box. Details in `design/backlog.md`. Also required before the upload-flow restyle.
- [ ] **T-a manual run** (Batch T-a, `78e91e9`). Stored areas on Dashboard and Wound history match pre-extraction values; calibration (reference line, scale pill, zoom/draw) and box drawing behave as before. **Must be done before Batch 6.**
