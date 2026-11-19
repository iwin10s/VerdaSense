# Dressing recommendation API — Flutter integration guide

For: Wing Teng (and anyone maintaining the app).

The point of this API: **the app integrates it once.** Tee Qi Jing can change rules, retrieval, the language model
and its prompt on the backend without any Flutter change, as long as the response contract below stays the same.

## Configuration

One setting in `.env` (already used by the evidence preview):

```
VERDASENSE_RETRIEVAL_API_BASE_URL=https://qijingtee1227-verdasense-dressing.hf.space
```

If it is unset, both buttons are hidden and the app behaves as in P2-C. Never put API keys in `.env` or the APK; the
backend holds all secrets.

## Request

```
POST {base}/v1/research/recommend
Authorization: Bearer <current Supabase access token>
Content-Type: application/json

{"wound_id": "<saved wound UUID>"}
```

The backend reads the user's own saved T.I.M.E. assessment through Supabase RLS. The app sends **no** clinical
values, user ID, rules or prompts.

## Response: `verdasense.recommendation.v1`

```json
{
  "contract_version": "verdasense.recommendation.v1",
  "request_id": "…",
  "status": "deterministic_only",
  "generated": false,
  "recommendation": {
    "dressing_categories": [],
    "explanation": "Rule check: … classified as Type 2 … This label alone does not select a dressing. …",
    "explanation_source": "deterministic",
    "cautions": ["…"],
    "referral_message": null
  },
  "assessment": {"wound_id": "…", "values_used": {"…": "…"}, "value_sources": {"…": "…"}},
  "rules": {"rule_status": "VALID", "type_id": "TYPE_2", "missing_fields": [], "active_rules": ["…"]},
  "evidence": [{"ref": "S1", "parent_id": "…", "source_id": "…", "title": "…", "section": "…", "location": {"page": 3}}],
  "safety": {"checks_passed": null, "problems": []},
  "limitations": ["<disclaimer>", "<status note>", "…"],
  "serving_version": "<opaque; for traceability only>",
  "timings_ms": {"supabase_read": 0, "rules": 0, "retrieval": 0, "generation": 0, "validation": 0, "total": 0}
}
```

**`status`**: display by status; do not infer it from other fields.

| status | Meaning | What the app shows |
|---|---|---|
| `complete` | A live model output that passed the backend's checks | categories, AI-generated explanation, cautions, sources |
| `deterministic_only` | Generation is off; rule checks and sources only | "No recommendation generated yet", the rule-check text, cautions, sources |
| `mock_test` | Synthetic test output for integration testing | "Test output, not a recommendation" |
| `safety_blocked` | The generated output failed the checks | "Suggestion withheld" |
| `insufficient_input` | The saved assessment is incomplete | "Not enough information" |
| `unavailable` | Retrieval or generation failed | "The recommendation service is unavailable" |
| anything new | Future statuses | treat as unavailable |

When `status` is `complete`, each category looks like
`{"code": "FOAM", "name": "Foam (including silicone foam)", "citation_refs": ["S1"], "citations": ["<source_id>"]}`. With
`deterministic_only` the list is empty, because no rule maps an assessment to dressing categories.

**`explanation_source`**: `llm`, `deterministic`, `mock` or null. The screen labels it as "AI-generated explanation
(research)", "Rule check (not AI-generated)" or "Test text (not AI-generated)".

**`generated`** is true only when `status == complete`. The app also enforces that.

**`cache`** (P4-C, optional; older backends omit it and the app copes):

```json
"cache": {
  "evidence": "saved",            // saved | new | uncached | null
  "recommendation": "saved",      // saved (shown from the saved result) | new | new_unsaved | none
  "saved_at": "2026-11-19T10:00:00Z",
  "saved_versions": 2,
  "regenerate": {"available": false, "reason": "Generation is switched off on the server."}
}
```

The app shows "Saved recommendation · date" when `recommendation == "saved"`, and enables **Regenerate** only when
`regenerate.available` is true (otherwise it shows `reason`). It never decides this itself.

## Live progress: `POST {base}/v1/research/recommend/stream` (P4-C)

Same headers and body as `/recommend`, plus optional `"regenerate": true` (only after the user confirms the cost
dialog). HTTP errors (401/404/422/503) come back as normal JSON before any stream starts. Otherwise the response is
`text/event-stream`:

```
: open

event: assessment_loaded
data: {"stage": "assessment_loaded", "seq": 1, "elapsed_ms": 410.2}

event: evidence_ready
data: {"stage": "evidence_ready", "seq": 4, "elapsed_ms": 9800.0, "source_count": 7, "cached": false}

: keepalive

event: complete
data: {"stage": "complete", "result": { ...the same verdasense.recommendation.v1 response... }}
```

| Event | Meaning (all are real backend steps) |
|---|---|
| `assessment_loaded` | the saved assessment was read |
| `rules_completed` | rule checks done |
| `cached_result` | a saved validated recommendation was found (no retrieval or model call follows) |
| `retrieval_started` | RET-C1 is running (only on a cache miss) |
| `evidence_ready` | `source_count` sources; `cached` true when they came from the saved snapshot |
| `waiting_for_generation` | another request is already generating for this check; this one waits for it |
| `generation_started` / `validation_started` | the model call / the backend checks |
| terminal: the final `status` name (`complete`, `deterministic_only`, `safety_blocked`, …) | `data.result` is the full response |
| `error` | unexpected server failure; show the error state |

No model text is ever streamed; the categories and explanation arrive only inside the final result, after the
checks passed. Lines starting with `:` are comments/keepalives (every 10 s).

**App rules** (already implemented in `RecommendationClient.recommendStream` and `RecommendationScreen`):

- One request per screen opening. No automatic reconnect. "Try again" sends a new normal request; the backend never
  starts a second paid generation for the same saved assessment from it (only an explicit Regenerate can).
- Closing the screen cancels the connection; the backend still finishes and saves the result, so reopening shows it.
- If the stream goes silent for 45 s or ends without a result, show the error state with "Try again".

## Caching (backend only; nothing to do in Flutter)

- The evidence (RET-C1) for one saved check's assessment is computed once and saved; "View supporting evidence" and
  the recommendation reuse it. `retrieval.cache_used` in the evidence response says which.
- A recommendation that passed the backend checks is saved and shown again without a new model call, also while
  generation is switched off. Regenerate adds a new version and keeps the old ones.
- Editing an assessment's values (if ever allowed) gives a new cache version automatically.

**HTTP errors:**

| Code | Meaning |
|---|---|
| 401 | `auth_missing` / `auth_invalid` |
| 404 | `assessment_not_found` (also for another user's check) |
| 422 | invalid body |
| 503 | not ready / starting |

The app reuses the evidence screen's error messages.

## Flutter code (already in this branch)

- `packages/wound_repository/lib/src/retrieval/recommendation_client.dart`: `RecommendationClient.recommend(woundId)`
  returns `RecommendationResult`; `recommendStream(woundId, regenerate: false)` returns the stage events and the final
  result (P4-C). Errors are `EvidenceException`, the same kinds as the evidence API.
- `lib/screens/analysis/views/recommendation_screen.dart`: the display only. Live stages from the stream, saved label,
  confirmed Regenerate. One request per opening; Try again after an error.
- `lib/screens/analysis/views/time_assessment_card.dart`: a **View dressing recommendation** button under a saved
  assessment, shown when the client is configured.
- `lib/main.dart` / `lib/app.dart`: the client is built from the same base URL and provided with
  `RepositoryProvider`.

**What must stay out of Flutter** (a test checks this): model or provider names, prompt text, Type-to-dressing rules
and dressing-class logic.

## Changing the backend later (no Flutter change)

| To change | Edit, in `rag-for-beginners/V6_APP_DEMO/dressing_service/` |
|---|---|
| Prompt | `prompt_recommendation.txt` |
| Model | Space variable `VS_GEN_MODEL` |
| On/off/test | `VS_GEN_MODE` = disabled / mock / live |
| Rules | `rules.py` (`TYPE_DRESSING_CATEGORIES`, `CAUTION_TEXT`, `WITHHELD_BY_RULE`) |
| Checks | `validator.py` |

Then redeploy the Space. Only a change to the response shape would need a new contract version and a Flutter update.
