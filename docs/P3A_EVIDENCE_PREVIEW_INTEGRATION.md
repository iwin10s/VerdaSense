# P3-A — Evidence preview (mobile integration note)

18 Nov 2026. Branch `feat/mobile-p3a-retrieval-preview-20261118` (from P2-C `4fc2d2d`). The backend and the full P3-A
results are in `rag-for-beginners/V6_APP_DEMO/P3A_HOSTED_RETRIEVAL_ENGINEERING_REPORT.md`.

## What changed

- `packages/wound_repository/lib/src/retrieval/evidence_client.dart`: `EvidenceClient`. It sends
  `POST /v1/research/retrieve {"wound_id"}` with the user's Supabase token and parses `verdasense.retrieval.v1`.
  - It sends no clinical values; the server reads the saved, confirmed assessment itself.
  - One attempt per tap: no silent retries.
  - Error kinds: notSignedIn, unauthorized, notFound, incomplete, notReady, connection, timeout and badResponse.
- `lib/screens/analysis/views/evidence_screen.dart`: **Supporting evidence**, labelled as a research preview, not a
  treatment recommendation and not clinician-checked.
  - It makes one request per opening, and never re-requests on rebuild.
  - It has loading, error and Try again states, plus an "insufficient evidence" state.
  - It lists each source's title, section and location (citations only, no excerpts).
  - It has a collapsed **Research details** panel: round trip, stage timings, the values used, delivered IDs, the
    KB release/config and the request ID.
- `time_assessment_card.dart`: a **View supporting evidence** button under a saved assessment. It appears only when an
  `EvidenceClient` is provided.
- `main.dart` / `app.dart`: `VERDASENSE_RETRIEVAL_API_BASE_URL` (in `.env`) builds the client. If it is unset, the
  preview is hidden and the P2-C behaviour is unchanged.

Nothing else was redesigned. Saving, the confirmed assessment and the CV flow are untouched, and nothing is written.

## Configuration

`.env` (not committed): `VERDASENSE_RETRIEVAL_API_BASE_URL=https://qijingtee1227-verdasense-dressing.hf.space`.
For local development with the laptop service, use `http://10.0.2.2:8020` (debug cleartext only).

## Verified

| | Result |
|---|---|
| Laptop service with the frozen KB, real Supabase session (emulator) | "P2C TEST wound": 7 sources, B4000 3733 tokens, app round trip 12.5 s (server: embedding 1.3 s, search 0.1 s, rerank 9.5 s). Values used included moisture = High, the user's correction. |
| Hosted `VerdaSense-Dressing` (no KB uploaded) | The real token was accepted, then 503 `kb_unavailable`; the app shows "The evidence service isn't ready" with Try again |
| `flutter test` | 758 passed (5 new) · package 60 passed (4 new) · analyzer: no new issues · debug APK builds |
