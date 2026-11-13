# Release checklist

Run before each release build. The first real-device test also counts as a release check.

## Measurement and upload
- [ ] **Portrait photo rotation (EXIF) test.** Run one portrait photo (EXIF orientation 6) with an off-centre wound through the real Space, via both the gallery path (simulator is fine) and the camera path (real device). The returned mask overlay must line up with the drawn box. Details in `design/backlog.md`. Also required before the upload-flow restyle.
