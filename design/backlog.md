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
- No appointment-type field exists. `book-slot` always requests a Google Meet link, so every booking has `meet_link`, which can't tell online from in-person visits.
- Until a type field exists (e.g. `appointment_type: online | in_person`, set at booking), the app shows no "Online" label and no Meet link in the Booked dialog or AppointmentCard.
- Needs: DB column, a `book-slot` change (only request a Meet link for online), a model field, and a type choice in the booking UI.

## Dressing guidance data source
- The Latest tab has a DressingGuidanceCard with three states: noGuidance / aiSuggestion / clinicApproved. There is no data source yet, so it always shows "Dressing guidance isn't available for this check yet."
- Needs: where suggestions come from (Space output or a rules table), a field on the wound record (e.g. `dressing_suggestion`), and clinic approval tied to doctor review. Touches the wound repository interface.

## Doctor review (human-in-the-loop)
- The UI already supports optional review fields: ReviewChip ("Reviewed · Dr. <surname>" / "Awaiting review"), DoctorNoteCard (Latest = that check's note; Progress = the wound's most recent note).
- Needs: fields such as `review_status`, `reviewer_name`, `note`, `noted_at` on the wound record, plus a clinician dashboard to write them. Touches the wound repository interface.
- Until it's live, the UI shows "Awaiting review" and the line "Measured by AI. Ask your clinic if you're unsure."; the phrase "Your clinic reviews every check" must not appear.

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
