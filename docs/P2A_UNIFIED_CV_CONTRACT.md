# Unified CV contract — `verdasense.cv.v1` (proposed, 18 Nov 2026)

This is the stable interface between the Flutter app and a **researcher-controlled backend**. The backend talks to the CV Spaces, so models, Spaces and thresholds can change without changing the app.

The Dart parser and the seven-field draft live in `packages/wound_repository/lib/src/cv/`. The backend doesn't exist yet; it is P2-B work.

## Architecture

```
Current:  App ──Gradio /predict (public, no auth)──► wingteng/WoundSegmenter (legacy copy)
Target:   App ──POST /v1/cv/analyze (Supabase JWT)──► VerdaSense backend
                                                       ├─► qijingtee1227/WoundSegmenter  /detect, /segment
                                                       └─► Micole07/TIMENet              /gradio_segmentation_api
```

| Backend (researcher) | Mobile (Wing Teng's app) |
|---|---|
| Normalise the image (EXIF transpose, cap the long side) and report the size actually used | Send the photo plus at most one box in pixels of that same oriented image |
| Call the Spaces; parse their own formats | Parse only `verdasense.cv.v1` |
| Keep score types and thresholds separate per model | Show results; never compare different score kinds |
| Map model labels to V6 labels with a named mapping table; keep the raw label | Accept only exact V6 labels; anything else leaves the field empty |
| Report missing outputs, never a default value | Build the T.I.M.E. draft; require the user to confirm each predicted field; collect Notes |
| Timings, model revisions, request ID | Keep the existing Supabase saving |

## Request

`POST /v1/cv/analyze` (multipart/form-data, `Authorization: Bearer <Supabase access token>`)

| Field | Required | Meaning |
|---|---|---|
| `file` | yes | JPEG or PNG photo |
| `bbox_xyxy` | no | JSON `[x1,y1,x2,y2]` in pixels of the photo **after EXIF orientation**. If absent, the backend runs YOLO and uses its box (`box_source: "model"`). |
| `pixels_per_cm` | no | From the reference-object step |
| `stages` | no | Comma list from `detect,segment,ime`; the default is all |
| `client_request_id` | no | For retries and duplicate suppression |

v1 takes **exactly one** wound box. Multiple boxes need a UI decision in P2-B.

## Response

```json
{
  "contract_version": "verdasense.cv.v1",
  "request_id": "uuid",
  "status": "complete | partial | failed",
  "image": {"width": 1000, "height": 800, "orientation_normalized": true},
  "detection": {
    "status": "ok", "box_source": "model | user",
    "confidence": 0.62, "confidence_kind": "yolo_box_confidence",
    "bbox_xyxy": [100, 120, 600, 520]
  },
  "segmentation": {
    "status": "ok | rejected | …",
    "mask_quality_score": 0.91, "score_kind": "mobilesam_predicted_iou",
    "mask_accepted": true, "acceptance_threshold": 0.75,
    "area_px": 81234, "area_cm2": null,
    "images": {"overlay": {"url|b64": "…", "mime": "image/webp"}, "mask": {…}, "tissue_map": {…}}
  },
  "tissue": {
    "status": "ok", "necrotic_pct": 10.0, "slough_pct": 30.0, "granulation_pct": 60.0,
    "denominator": "classified_wound_pixels", "cluster_quality": 0.48
  },
  "ime": {
    "status": "ok", "mask_source": "timenet_independent_mobilesam",
    "infection": {"raw_label": "Non-Infected", "v6_label": "Not infected", "confidence": 0.81,
                  "mapping_id": "timenet-850b80f->v6-r1", "mapping_clinically_verified": false},
    "moisture": {…}, "edge": {…}
  },
  "models": [{"stage": "segmentation", "service": "qijingtee1227/WoundSegmenter", "revision": "44d34ff",
              "weights_sha256": "6dbb9052…"}],
  "timings_ms": {"normalize": 0, "detection": 0, "segmentation": 0, "ime": 0, "total": 0},
  "missing": ["edge:rolled_undermined_not_modelled"],
  "warnings": ["Research prototype output; not a clinical assessment."],
  "error": null
}
```

Stage `status` values: `ok`, `rejected` (ran, but failed its own acceptance rule), `unavailable`, `failed`, `skipped` (an earlier stage didn't give it what it needs), `not_requested`.

The overall `status` is `complete` only when every requested stage is `ok`. It is `partial` when some stage is usable, and `failed` otherwise, in which case `error` holds `{code, message}`. HTTP 200 carries all three values; 4xx/5xx are for transport, auth and validation errors only.

## Field rules

- **Null means not reported.** `0` is a real measurement. The backend must turn the researcher's Space all-zero output for an empty mask into `status: "skipped"` with null values.
- **Score types are never compared:** `yolo_box_confidence`, `mobilesam_predicted_iou` (mask quality), `cluster_quality` (K-means silhouette) and IME `confidence` (temperature-scaled softmax maximum). The backend applies each model's own acceptance rule and reports the result in `mask_accepted` and `status`.
- **Tissue** is reported only when all three values are present. Values pass through **unchanged** (1-decimal upstream rounding). They aren't rescaled to 100; the user edits them.
- **IME labels:** the backend sets `v6_label` only from the named mapping table below; unknown labels give `v6_label: null`. The app uses a label only if it exactly matches the V6 vocabulary.
- **Notes** are never produced by CV.
- **Boxes and images:** every pixel box is tied to `image.width/height`. If the size differs from the image the app drew on, the app scales the box (`PixelBox.scaledTo`) or rejects it.

## Label mapping `timenet-850b80f->v6-r1`

This is the same mapping as `V6_APP_DEMO/inputs.py`. It is **not clinically verified**.

| Axis | Model label | V6 label | Note |
|---|---|---|---|
| infection | Non-Infected | Not infected | |
| infection | Infected | Locally infected | Assumption: the model doesn't distinguish local from spreading infection. Always shown as a suggestion. |
| moisture | Dry / Moderate / Wet | Low / Moderate / High | Vocabulary bridge, as in the rule engine |
| edge | Advancing / Not Advancing | Advancing / Non-advancing | **Rolled/undermined is never predicted**; manual entry only |
| tissue | Necrotic / Slough / Granulation | `necrotic_pct` / `slough_pct` / `granulation_pct` | Share of classified wound pixels; no epithelial class |

## Seven-field draft (mobile)

`TimeAssessmentDraft.fromCv(result)` fills a field only from an `ok` stage and a valid value. Every filled field starts as `modelPrediction`.

The user then either:
- **confirms** the value, which becomes `modelConfirmed`; or
- **edits** it, which becomes `manualCorrection` (the model value is kept for provenance); or
- **enters** a value where there was no prediction, which becomes `manualEntry`.

`validate()` mirrors the V6 `rule_engine._validate`:
- all seven fields present;
- percentages are numbers in 0–100;
- necrotic + slough ≤ 100;
- the three tissue values total 100 within 1e-8;
- exact V6 labels;
- Notes are text of at most 8000 characters.

In addition, the draft is **not ready while any model prediction is unconfirmed**. The 25% Type 1–8 rule isn't used or changed here.

## Minimal P2-B plan

1. **Backend (researcher, local first).** Add `/v1/cv/analyze` by reusing the V6 demo adapters: `normalize_image` (EXIF), `WoundSegmenterClient` (`/detect`, `/segment`) and `TIMENetClient` (`gradio_client`, `parse_label`). Run it on `127.0.0.1`; the emulator reaches it at `10.0.2.2`. Verify the Supabase JWT, cap image size, log no images.
2. **Space fix (researcher's Space, separately approved).** Return nulls instead of 0.0 when no tissue is classified, and EXIF-transpose on input. Without this, the backend handles both cases itself.
3. **Mobile (with Wing Teng).** Add a `CvAnalysisClient` (http POST + `CvAnalysisResult.fromJson`) behind the existing `WoundRepository`. Keep `saveWoundWithResults`; map overlay/mask/tissue images and tissue values into the existing `InferenceResult`. Replace the 0.80 check with `segmentation.mask_accepted`. Use `area_px` for the scale check. Add a review screen for the seven-field draft.
4. **Test.** Use one approved **synthetic** image for a controlled transport run. Record per-stage timings, cold vs warm.

## External dependencies

- Micole's agreement to call TIMENet from the backend, and ideally a pinned Gradio version.
- Wing Teng's agreement on mobile responsibilities and on retiring the `/predict` path.
- An approved synthetic test image.
- A decision on multi-box support, and on whether IME should reuse the researcher's mask (that needs a TIMENet change, owned by Micole).
- Hosting and authorization for the backend (see the 18 Nov audit); no deployment is authorized yet.
