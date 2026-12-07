# VerdaSense — Component Inventory

Status: **revision 26: reviews 1–24 applied, Batch 7 recorded** · Created 13 Nov 2026 · Revised 15 Nov 2026 · Branch `redesign`

Revision 2 changes: the answers to §9 are now built into §1–§8. §9 is split into a decision log (9a) and the questions still open (9b). The measurement tests now come right after Batch 0 (§8). The stateless rule is relaxed to allow ephemeral UI state (§3). I also investigated two measurement questions: area source (§7c) and the letterbox box conversion (§7a).

Sources:
- Stitch project **"HealingVision Patient App UI"** (`projects/10851460725529161323`), **confirmed as the source of truth**. All 22 screens were fetched fresh with `list_screens` and `download_file` (HTML) on 13 Nov 2026.
- `design/design.md` (lowercase; CLAUDE.md now uses this name).
- `design/backlog.md`.
- A scan of `lib/` covering `lib/components`, `lib/widgets` (since deleted), `lib/theme`, all screen files and their private widgets.

Conventions in this document:
- **Shared component** = goes in `lib/components/` and is exported from `components.dart`.
- **Screen widget** = goes in `lib/screens/<feature>/widgets/`. It is used by one feature only.
- **Section** = a layout block built inline in the screen from shared components. It is not a separate widget class.
- "not in Stitch" = a state or variant I am proposing because Stitch does not show it.

---

## 1. Screen list

### 1a. Stitch screens → Flutter files

| # | Stitch screen | Replaces (Flutter file) | Notes |
|---|---|---|---|
| 1 | Sign in — Mobile | `lib/screens/auth/views/sign_in_screen.dart` | |
| 2 | VerdaSense Wound Care AI (PROTOTYPE_V2) | — | Its HTML is identical to "Sign in — Mobile". **Ignored** (decided). |
| 3 | Create Account | `lib/screens/auth/views/sign_up_screen.dart` | |
| 4 | Reset Password | "Forgot password" `AlertDialog` inside `sign_in_screen.dart` | This is a bottom sheet over Sign in that sends a reset link. It is **not** `reset_password_screen.dart`, which is the set-new-password screen reached from a deep link. |
| 5 | Home — Returning Patient (Refined) | `lib/screens/home/views/home_screen.dart`, plus the top bar and nav in `app_shell.dart` | |
| 6 | Home — New Patient (Refined) | `home_screen.dart` (empty state) | |
| 7 | My Wounds | `lib/screens/home/views/past_records_screen.dart` | New **Wounds** tab (decided: Stitch IA). Lists wound sites (site = `woundType`). No wound status (dropped). |
| 8 | Analysis Result — Left Leg | `lib/screens/analysis/views/analysis_results_screen.dart` | Wound detail → **Latest** tab, Outline view. |
| 9 | Analysis Result — Tissue Map | `analysis_results_screen.dart` | Latest tab, Tissue map view. |
| 10 | Left Leg — Progress (Wound Size) | `lib/screens/dashboard/views/dashboard_screen.dart` | Wound detail → **Progress** tab. Its "Progress history" section shows the most recent checks, plus "View all", which pushes `wound_history_screen.dart` for this site. |
| 11 | Left Leg — Progress (Tissue) | `dashboard_screen.dart` | Progress tab with the Tissue toggle. |
| 12 | Left Leg — Compare | `lib/screens/comparison/views/comparison_history_screen.dart` | Wound detail → **Compare** tab. Absorbs the A/B picker from Home's "Comparison" tab. |
| 13 | 16 Sep vs 14 Oct 2026 | `lib/screens/comparison/views/comparison_results_screen.dart` | |
| 14 | New Wound Check — Step 1 of 3 | `lib/screens/upload/views/upload_main_screen.dart` | Shown as **Step 1 of 4: Choose** (decided). |
| 15 | Mark the wound (Step 2 of 3) | `lib/screens/upload/views/bounding_box_screen.dart` | **Geometry-limited**, see §7. Shown as **Step 3 of 4: Mark**. Step 2 of 4 "Set scale" is the reference screen. |
| 16 | Step 3 of 3: Analysing | **new** — `lib/screens/upload/views/analysing_screen.dart` | Today this is the loading state on the BoundingBox button plus a success dialog. Shown as **Step 4 of 4: Analyse**. Indeterminate, no percentage. |
| 17 | Analysis Incomplete | **new**, as a state of the same `analysing_screen.dart` | Today this is the error `AlertDialog` in BoundingBox. |
| 18 | Appointments | `lib/screens/appointment/views/appointment_main_screen.dart` (Upcoming) | |
| 19 | Appointments — Past | `appointment_main_screen.dart` (Past) | |
| 20 | Book appointment | `lib/screens/appointment/views/book_appointment_screen.dart` | |
| 21 | Appointment Booked — Centered | Dialog opened from `book_appointment_screen.dart` | Today this is a SnackBar. Keeps "Add to calendar". **No Meet link and no "Online" label** until an appointment-type field exists (see §6 Book). |
| 22 | Profile | `lib/screens/profile/views/profile_screen.dart` | |

**New container (not a Stitch screen, implied by 8–12):** a wound detail screen with app bar "<wound site>" and segmented tabs Latest / Progress / Compare that hosts screens 8–12. It needs a new file, `lib/screens/wound_detail/views/wound_detail_screen.dart`. **Decided.** It absorbs the Analysis tab, the Dashboard tab, Past records' per-check lists and Home's Comparison tab.

**Navigation (decided):** Stitch IA, 4 tabs: **Home, Wounds, Appointments, Profile**. No centre camera. "New wound check" is reached from Home and from the Wounds tab. The BLoC work this needs is listed in §8 as Batch IA.

### 1b. Existing screens NOT in Stitch — theme and components only, layout unchanged

| File | What it is |
|---|---|
| `lib/screens/auth/views/reset_password_screen.dart` | Set a new password after the recovery deep link. Theme only, with `AppTopBar.title('New password')` (decision AD). |
| `lib/screens/upload/views/capture_screen.dart` | Live camera with shutter |
| `lib/screens/upload/views/reference_object.dart` | Scale calibration line (**geometry-sensitive**, see §7) |
| `lib/screens/appointment/views/appointment_details_screen.dart` | Appointment detail, cancel, call, directions |
| `lib/screens/dashboard/views/wound_history_screen.dart` | All checks for one wound site. **Kept, theme-only** (decided). Reached from Progress → "Progress history" → "View all", and only shows the current site's checks. Layout unchanged. When it is designed in Stitch, it gets replaced in place. |
| `lib/screens/home/views/app_shell.dart` | Shell only. Its top bar and nav are in Stitch; its gradients are removed. |
| `FullScreenImageViewer` (inside `analysis_results_screen.dart`) | Image zoom page. Moves to components (§3, C27). |
| Dialogs: Terms & Conditions (sign up), Add New Wound Type (upload), Change Password (profile), Cancel appointment confirm, Enter real-world length (reference) | Restyled with `AppDialog` and `AppTextField` |
| `lib/screens/profile/widgets/clinic_autocomplete_text_field.dart` | Clinic search field. Not in Stitch, which shows a "My clinic" row only. |
| `lib/screens/comparison/views/compare_progress_screen.dart` | **Deleted** in `23fe7b1` (it was unused). |
| `lib/screens/upload/views/time_review_screen.dart` | T.I.M.E. review before saving (unified CV only, PR #1). Built from components and tokens; no Stitch design. |
| `lib/screens/analysis/widgets/time_assessment_card.dart` | Saved T.I.M.E. assessment on a check (PR #1). Shown only with the CV API configured and only for checks that have an assessment. |
| `lib/screens/analysis/views/evidence_screen.dart`, `recommendation_screen.dart` | Supporting evidence and dressing recommendation (research preview, PR #1). Shown only when the retrieval API is configured. |
| Mark: YOLO banner in `bounding_box_screen.dart` | Unified CV only (PR #1): a detection banner above the canvas, one box per check. Approved; the canvas gets shorter, boxes still convert with the measured canvas size. |

---

## 2. Tokens

### 2a. Font

- **Family:** Inter, by Rasmus Andersson. All Stitch screens use Inter only.
- **Weights:** 400 Regular, 500 Medium, 600 SemiBold, 700 Bold. Stitch also uses `font-extrabold` (800) for the Home metric; I am mapping that to 700.
- **Where to get it:**
  - Google Fonts: https://fonts.google.com/specimen/Inter
  - Upstream releases: https://github.com/rsms/inter/releases
- **Licence:** SIL Open Font License 1.1. Free to bundle in apps. Ship `OFL.txt` with the font and register it with `LicenseRegistry`.
- **How to ship it:** bundle static TTFs in `assets/fonts/` (`Inter-Regular`, `Inter-Medium`, `Inter-SemiBold`, `Inter-Bold`) and declare them in `pubspec.yaml`. Do **not** use the `google_fonts` runtime fetch: it needs network access, and this is a health app.
- **Current state:** `app_view.dart` sets `fontFamily: 'Poppins'`, but no Poppins asset is declared, so the app silently falls back to Roboto / SF.

### 2b. Colours (proposed `AppColors`)

**Confirmed.** Values follow the prose in design.md. Where the Material 3 frontmatter or Stitch HTML disagree (see 2g), these values win.

| Token | Hex | Role |
|---|---|---|
| `canvas` | `#F7FAFF` | Scaffold background |
| `surface` | `#FFFFFF` | Cards, sheets, inputs, nav bar |
| `surfaceSubtle` | `#F1F3FF` | Tonal fills: info callouts, segmented track, legend rows, inactive time slots |
| `surfaceSelected` | `#EFF4FF` | Selected rows, latest-row highlight, icon tile background |
| `primary` | `#2563EB` | Actions and active state only. Never `#004AC6`. |
| `primaryPressed` | `#1D4ED8` | Pressed / hover |
| `onPrimary` | `#FFFFFF` | Text and icons on primary |
| `textHeading` | `#163B65` | Headings, metric values |
| `textBody` | `#172B4D` | Body text |
| `textSecondary` | `#64748B` | Metadata, labels, timestamps |
| `textDisabled` | `#94A3B8` | Placeholder, disabled text |
| `border` | `#E2E8F0` | 1px card and container borders |
| `borderInput` | `#CBD5E1` | Input borders |
| `divider` | `#F1F5F9` | Rules inside cards |
| `success` / `successBg` | `#047857` / `#ECFDF5` | Emerald, "good". Area getting smaller, negative area delta, booked/completed. Never teal. |
| `warning` / `warningBg` | `#B45309` / `#FFFBEB` | No clear change, awaiting review, emergency banner |
| `danger` / `dangerBg` | `#B91C1C` / `#FEF2F2` | Area getting larger, positive area delta, errors, sign out |
| `dangerBorder` | `#FCA5A5` | Destructive button border (design.md) |
| `tissueGranulation` | `#DC2626` | Tissue bar / legend (confirmed). It shares a hue with danger red, so it always appears next to its label "Healthy (granulation)". Danger states always carry their icon. |
| `tissueSlough` | `#EAB308` | Tissue bar / legend |
| `tissueNecrotic` | `#1E293B` | Tissue bar / legend |
| `overlayHealed` | `#86EFAC` | Comparison overlay legend (healed area) |
| `overlayRemaining` | `#FCA5A5` | Comparison overlay legend (remaining wound) |
| `scrim` | `#0F172A` at 45% | Sheet and dialog barrier |
| `chartGrid` | `#E8EDFF` | fl_chart grid lines |

Accessibility note: design.md lists the feedback text colours as `#059669`, `#D97706` and `#DC2626`. On their tinted backgrounds these contrast at about 3.6:1, 3.0:1 and 4.4:1, which fails WCAG AA (4.5:1) for small text. I proposed one shade darker for each (`#047857`, `#B45309`, `#B91C1C`). The original values can still be used for icons and borders.

### 2c. Typography (proposed `AppTypography`, all Inter)

Changes from design.md are bold.

| Style | Size / line height | Weight | Letter spacing | Use |
|---|---|---|---|---|
| `headlineLg` | 30 / 38 | 700 | −0.02em | Rare (auth brand) |
| `headlineMd` | 24 / 32 | 600 | −0.015em | Page hero: greeting, "Sign in", "Create account" |
| `headlineSm` | 20 / 28 | 600 | −0.01em | Tab app bar titles, sheet and dialog titles |
| `titleMd` | 17 / 24 | 600 | −0.01em | Card titles, detail app bar title, list row titles |
| `bodyLg` | 16 / 24 | 400 | 0 | Long instructions |
| `bodyMd` | 15 / 22 | 400 | 0 | Default body |
| `bodySm` | **14 / 20** (was 13/18) | 400 | 0 | Secondary text, subtitles, helper and caption text |
| `metricDisplay` | 28 / 34 | 600 | −0.02em | Wound area values |
| `button` | 15 / 20 | 600 | 0 | Button labels (design.md: "15px SemiBold") |
| `labelMd` | **14 / 18** (was 13/16) | 600 | +0.01em | Chips, tabs, field labels |
| `labelSm` | **12 / 16** (was 11/14) | 500 | +0.02em | **Restricted (decided):** ONLY chart axis ticks, bottom-nav labels and uppercase overlines. Everything else is ≥14px, including chips, captions, timestamps, legends and in-bar labels. |

### 2d. Spacing (`AppSpacing`)

| Token | px |
|---|---|
| `xs` | 4 |
| `sm` | 8 |
| **`smd`** | **12**. Not in design.md, but Stitch uses `gap-3` / `p-3` everywhere. Proposed as an addition. |
| `md` | 16. Card padding, gap between cards |
| `lg` | 24 |
| `xl` | 32 |
| `pageMargin` | 20. Horizontal screen margin |
| `gutter` | 16 |
| `maxContentWidth` | 560. Tablet |
| `minTouchTarget` | 48 |
| **`buttonPaddingH`** | **20**. Horizontal padding inside `AppButton`. A dedicated token rather than reusing `pageMargin` (review 10). |
| **`cardPaddingLg`** | **20**. `AppCardPadding.lg`. A dedicated token, same reasoning (review 10). |

### 2e. Radii (`AppRadii`)

| Token | px | Use |
|---|---|---|
| `sm` | 4 | Checkbox |
| `md` | 8 | Segment thumb, time slot, small tags inside cards |
| `lg` | 12 | **All** cards, inputs, buttons, banners and image frames (design.md "uniform 12px") |
| `sheet` | 24 | Top corners of bottom sheets and dialogs (proposal; Stitch uses 24 and 28) |
| `full` | 9999 | Status chips, avatar, segmented pill toggle |

### 2f. Elevation, shadows and icons

- **Elevation:** zero everywhere. Depth comes from 1px `border` on `surface` over `canvas`. No gradients, no blur.
- **Strictly flat (decided):** no exceptions. Sheets and dialogs get the `scrim` plus a 1px `border`, with no shadow. There is no FAB; Appointments uses a top-bar "Book" button.
- **Icons (decided):** built-in Flutter `Icons` only (Material Icons, Apache 2.0); no new dependency. Stitch uses Material Symbols Outlined, so substitutes are:
  - `stethoscope` → `Icons.medical_services_outlined`
  - `dermatology` → `Icons.healing_outlined`
  - `calendar_clock` → `Icons.event_outlined`
  - Use the outlined variant for inactive items and the filled variant for the active nav item.
- **Theme mode (decided):** light theme only. `ThemeBloc` stays wired, and the dark `ThemeData` is set to the light theme until a dark palette exists.

### 2g. Mismatches: design.md prose vs design.md frontmatter vs Stitch

| Topic | design.md prose | design.md frontmatter / Stitch config | Stitch HTML actually uses |
|---|---|---|---|
| Canvas | `#F7FAFF` | `surface`/`background` `#F9F9FF` | Both, plus `#F4F6FC` on Progress |
| Primary | `#2563EB` | `primary` `#004AC6`, `primary-container` `#2563EB` | Buttons use both `bg-primary` (`#004AC6`) and `#2563EB` |
| Heading text | `#163B65` | `on-surface` `#041B3C` | Both, plus `slate-900` |
| Body text | `#172B4D` | `on-surface` `#041B3C` | Both, plus `slate-600` / `slate-700` |
| Secondary text | `#64748B` | `on-surface-variant` `#434655`, `outline` `#737686` | All three, plus `slate-400` / `slate-500` |
| Border | `#E2E8F0` | `outline-variant` `#C3C6D7` | `#E2E8F0`, `outline-variant/30`, `surface-container`, or no border at all |
| "Good" status | Emerald `#059669` | `tertiary` teal `#006058` / `#007B71` | Emerald on Home and Progress; teal on Analysis, Compare, Appointments |
| Radius | Uniform 12 | `DEFAULT` 8, `md` 12, `lg` 16, `xl` 24; the Stitch Tailwind config remaps `DEFAULT` 4, `lg` 8, `xl` 12 | 8, 12, 16, 20, 24 and 28 |
| `body-sm` / `label-md` / `label-sm` | — | 13 / 13 / 11 px | Below the 14px rule (§4) |
| Shadows / gradients | None | — | `shadow-sm` to `shadow-2xl`, header blur, Home and healing-card gradients |
| Bottom nav | 5 slots with a centre camera | — | 4 tabs, no camera. **Stitch wins (decided).** |
| Primary button height | 50 | — | 44, 48, 50, 52 and 54 |
| Feedback tiers | Emerald / ochre / crimson | Not defined | Partially used |

---

## 3. Components

Common rules for every component below:
- **Data in, callbacks out.** Components take plain values and callbacks.
  - A component **may** own ephemeral UI state, such as password visibility, expand/collapse, "Show more" or a chart tooltip. Such a component is a `StatefulWidget` whose state never leaves it.
  - A component **never** owns data, and never touches BLoCs, repositories, entities or network calls.
  - Components that own ephemeral state: `AppTextField` (obscure toggle), `AppDialog` (scroll controller for its visible scrollbar), `TissueCompositionBar` (expanded), `DoctorNoteCard` (show more), `WoundSizeChart` (touched point / tooltip).
- Imports only `lib/theme` and `lib/components`, plus `flutter`, `fl_chart`, `cached_network_image` and `intl` (all approved; `intl` is for `DateFormat` / `NumberFormat` in `formatters.dart`). Enforced by `test/components/import_rules_test.dart` (Batch 3).
- Components never import `lib/measurement/`. BLoCs map measurement results (e.g. `MeasuredAreaTrend`) to component enums (e.g. `AreaTrend`).
- Never takes `WoundImageModel`, `TissueComposition`, `AppointmentModel` or any other entity. The screen or BLoC maps the entity into the value classes listed here.
- Dates are passed as `DateTime` and formatted by `lib/components/formatters.dart` (decided; exported from `components.dart`): `"14 Oct 2026"`, `"10:30 AM"`, `"14 Oct 2026, 10:30 AM"`, area `"18.4 cm²"` / `"1,240 px²"`, signed delta with U+2212.
- **Initials (`initialsOf`, decision AG):** first letter of the first two words of a person's name, uppercased, **skipping the connector words** `bin`, `binti`, `bt`, `a/l`, `a/p` (case-insensitive): "Wing Teng" → "WT", "Tan Mei Ling" → "TM", "Muhammad bin Ali" → "MA", "Rajesh a/l Kumar" → "RK". One word → one letter; no name → `null` (AppAvatar shows a person icon). This picks initials only; it never derives a surname.
- **Doctor names:** shown as **"Dr. <display name from data>"**.
  - `formatDoctorName(String? displayName)` only prefixes "Dr. " to the name it is given. It never derives a surname, because Malaysian names break that: Chinese names put the family name first, and Malay names have no surname.
  - It returns **`null`** when there's no name. Components then hide the name line or byline entirely; e.g. `ReviewChip` shows just "Reviewed".
- **"—" is only for missing numbers** (area, delta, percent). It is never used for a missing name, date or text.
- **No sample or default data in components.** Every displayed value (dates, times, areas, deltas, names, percentages) comes from component inputs, which screens fill from BLoC state.
  - Components never contain Stitch sample values (e.g. "Dr. Lee", "18.4 cm²") and have no default data values.
  - Sample data lives only in `lib/dev/` (the gallery).
  - Every component that shows optional data must render sensibly when it's missing.

### Foundations

**C1 `AppButton`** — every button. *(Batch 1 final API, review 10.)*
- Variants: `AppButtonVariant { primary, secondary, tonal, text, destructive }` and `AppButtonSize { regular /*min 50*/, compact /*min 44*/ }`.
  - primary: `primary` fill, `onPrimary` text
  - secondary: `surface` fill, 1px `borderInput`, `primary` text
  - tonal: `surfaceSelected` fill, `primaryPressed` text
  - text: no fill, `primary` text
  - destructive: `surface` fill, 1px `dangerBorder`, `danger` text. The label must name the action.
- Inputs: `String label`, `bool isLoading = false`, `bool expand = true`.
- Callbacks: `VoidCallback? onPressed` (null means disabled).
- Slots: `Widget? leading`, `Widget? trailing` (icons, 20px).
- States:
  - enabled, pressed, disabled (`border` fill, `textDisabled` text)
  - **loading:** a 20px spinner replaces `leading`, the label stays visible, taps are ignored, and semantics read **"<label>, loading"**
  - **long label:** wraps, never truncates. Heights are **minimums**, so the button grows with wrapped text and text scale 2.0.
- Tokens: `button` text style, radius `lg` 12, horizontal padding **`AppSpacing.buttonPaddingH` (20, a dedicated token)**, icon gap `sm` 8, elevation 0. Compact is 44 visually but its tap area is padded to 48.
- Screens: all.
- Replaces: `ConfirmButton`, ad-hoc `ElevatedButton`s (Home "Compare Now", Dashboard "View All Records", Analysis "Try Again", Reference bottom button, slot retry), `TextButton`s in dialogs.
- Note: one `primary` per screen (design.md).
- Stitch difference (fresh, review 10): Profile "Edit profile" is a white, borderless button on a white card in Stitch. We use **`tonal`**, so it reads as a button.

**C2 `AppCard`** — white bordered container. *(Batch 1 final API, review 10.)*
- Variants: `AppCardVariant { outlined /*surface + 1px border*/, subtle /*surfaceSubtle fill, no border*/, selected /*surfaceSelected + 1.5px primary border*/ }` and `AppCardPadding { none, md /*16*/, lg /*20*/ }`.
- Inputs: `Widget child`, `bool showSelectedIndicator = true`, `String? semanticLabel`.
- Callbacks: `VoidCallback? onTap` (adds ink ripple, clipped to the radius, and a semantics button role).
- States:
  - default; pressed (when tappable)
  - **selected:** shows its own visible indicator, a `check_circle` icon in `primary`, top-right. Children that already show a tick (e.g. `RecordSlotCard`) set `showSelectedIndicator: false`. Semantics `selected: true`.
  - long content (grows)
- Tokens: radius `lg` 12, no shadow.
- Screens: all.
- Replaces: `Material(elevation:2)` cards, `_QuickActionCard`, `Container(boxShadow…)` panels.

**C3 `SectionHeader`** *(Batch 1 final API, review 10.)*
- Variants: `SectionHeaderStyle { title /*titleMd, textHeading*/, overline /*labelSm uppercase, textSecondary*/ }`.
- Inputs: `String title`, `IconData? icon` (overline only), `String? trailingText` (e.g. "5 total records", "2 active sites"), shown in **`textSecondary`**, not blue, so it doesn't look tappable (Stitch shows it in primary).
- Callbacks: `VoidCallback? onAction`, `String? actionLabel` (e.g. "View all"). The action shows only when both are set; it's blue `labelMd` text with a tap area ≥ 48 high.
- Slots: `Widget? trailing` (overrides trailing text / action).
- States: with or without action; **long title wraps to at most 2 lines, then ellipsis**, and the action stays visible (was 1 line; changed for text scale 2.0).
- Semantics: the title is a heading.
- Screens: Home, My Wounds, Progress, Compare, Profile groups, Upload Step 1.
- Replaces: `_SectionTitle` (home, analysis, comparison_results — 3 copies), `_SectionHeader` (home, dashboard — 2 copies), Profile's uppercase group labels.

**C4 `IconTile`** — tinted rounded square holding an icon. *(Batch 1 final API, review 10.)*
- Variants: `IconTileSize { sm /*28, icon 16, radius 8*/, md /*40, icon 22, radius 12*/, lg /*48, icon 26, radius 12*/, xl /*64, icon 32, radius 12*/ }` and `IconTileTone { primary, neutral, success, warning, danger }`.
  - Fill / icon colours: primary `surfaceSelected` / `primary`; neutral `surfaceSubtle` / `textSecondary`; success `successBg` / `success`; warning `warningBg` / `warning`; danger `dangerBg` / `danger`.
- Inputs: `IconData icon`, `String? semanticLabel` (null = decorative, excluded from semantics).
- Fixed size: doesn't grow with text scale. Meaning always comes from the adjacent text, so the tone is never the only signal.
- **No circle variant** (decided, review 10): Stitch's 24px circular tip icons use `IconTile.sm`; the Booked dialog's 56px circle check belongs to `AppDialog.success`.
- Screens: Home cards, empty states, doctor note, Step 1 options, Profile rows, booked dialog.
- Replaces: the circle `Container` in `ActionCard`.

**C5 `AppTextField`** *(Batch 2 final API, review 11.)*
- Variant: `AppTextFieldKind { text, password }`. `password` starts obscured and shows the eye toggle.
- Inputs: `TextEditingController controller`, `String label`, `String? hint`, `String? helperText`, `String? errorText`, `String? Function(String?)? validator`, `TextInputType? keyboardType`, `TextInputAction? textInputAction`, `TextCapitalization textCapitalization`, `Iterable<String>? autofillHints`, `bool enabled`, `bool readOnly`, `FocusNode? focusNode`.
- Callbacks: `ValueChanged<String>? onChanged`, `ValueChanged<String>? onSubmitted`, `VoidCallback? onTap`.
- Slots: `Widget? prefix`, `Widget? suffix` (ignored for password), **`Widget? labelTrailing`** (e.g. "Forgot password?" on the label row; Stitch difference #2).
- Multi-line (added 20 Nov 2026 for T.I.M.E. notes): `int? minLines`, `int? maxLines` (default 1), `int? maxLength` (counter under the field). Passwords stay single-line (assert).
- **Label above the field** (Stitch difference #1), sentence case, `labelMd` 14/600. Stitch uses 3 different label styles; this unifies them. Label and field are merged for screen readers.
- **Ephemeral state:** owns the obscure/visible toggle only. The toggle is 48×48 and its icon carries the semantics label "Show password" / "Hide password". No tooltip: tooltips are exposed to screen readers as tooltips, not as the button's name.
- The label row is a `Wrap`: at large text sizes `labelTrailing` moves under the label instead of overflowing. Found by the gallery smoke test at 360px / text scale 2.0.
- States:
  - empty, filled, focused (1.5px primary border)
  - **error:** `danger` border **plus** an `error_outline` icon and text below. Rendered via `errorBuilder`, so validator errors and `errorText` look the same; announced when they appear.
  - disabled, read-only (date of birth picker), long helper / error text (wraps)
- Tokens: label `labelMd` / `textBody`; text `bodyMd`; helper `bodySm` / `textSecondary`; error `bodySm` / `danger`; radius `lg`; gaps `xs`.
- Screens: Sign in, Create account, Reset sheet, Reset password, Profile edit, Change password, Add wound type, Reference length dialog.
- Replaces: `MyTextField`. Also styles `ClinicAutocompleteTextField`'s field.

**C6 `StateView`** — loading, empty and error. *(Batch 2 final API, review 11.)*
- Variants: `StateViewKind { loading, empty, error }` and `StateViewLayout { inline, fullPage }`.
- Inputs: `String title`, `String? message`, `IconData? icon` (defaults: empty → `inbox_outlined`, error → `error_outline`).
- Callbacks: `actionLabel` + `onAction` (`AppButton` primary); **`secondaryActionLabel` + `onSecondaryAction`** (`AppButton` text; Stitch difference #4).
- Slots: **`Widget? details`** (e.g. an InfoBanner tip). The `illustration` slot is **dropped**; the icon is always an `IconTile`.
- **Never draws its own card** (Stitch difference #3). Screens wrap it in `AppCard` when needed (e.g. the Home new-patient card).
- Tones: empty → `neutral`; **error → `warning`** (amber, calm; Stitch difference #5). Always icon and text.
- Layouts:
  - `inline`: min height 140, `IconTile.lg`, title `titleMd`, actions not full width
  - `fullPage`: `IconTile.xl`, title `headlineMd`, full-width actions at the bottom
  - **Inside scrollable parents (review 11):** `fullPage` fills the available height when it is bounded and lays out at its natural height when unbounded (e.g. inside a `ListView` or `SingleChildScrollView`). It never throws. Tested and shown in the gallery.
- States: each kind × layout, with and without a message, one or two actions, long message.
- Semantics: loading and error are live regions; the title is a heading.
- Screens: Home (records, new-patient empty), My Wounds empty (not in Stitch), Progress 0 checks, Appointments past empty, Analysis Incomplete (fullPage error), all list loading states.
- Replaces: `_LoadingPanel` ×2 (home, analysis), `_PlaceholderPanel` ×2 (home, analysis), `_EmptyDashboard`, `_EmptyCard`, `_FailureView` (dashboard), the Analysis failure `Center`, the "No image selected" text, the comparison bottom-sheet empty state.

**C7 `InfoBanner`** *(Batch 2 final API, review 11.)*
- Variants: `InfoBannerTone { info, neutral, warning, success, danger }` and **`InfoBannerLayout { banner, caption }`** (Stitch difference #6).
  - `banner`: tinted fill, radius `lg`, padding `md`, icon 20 at the top-left
  - `caption`: no fill, centred, icon 16 in `textSecondary`, `bodySm` 14 (Stitch uses 11–12px)
- Inputs: `String message`, `String? title`, `IconData? icon` (default per tone: info `info`, neutral `info_outline`, warning `warning_amber`, success `check_circle`, danger `error_outline`).
  - The **`title` is a bold lead-in in the same paragraph**, e.g. "**Emergency?** Go to the nearest…" (Stitch difference #7).
- Slots: `Widget? trailing` (e.g. "Capture now" compact button). Text and trailing share a `Wrap`, so trailing drops below the text at large text sizes (found by the gallery smoke test).
- Text is always `textBody` (captions `textSecondary`) for contrast. Every tone has its own icon, so tone is never colour alone.
- States: per tone × layout; with or without title; with trailing; long text.
- Screens:
  - AI disclaimer (Latest, Tissue map)
  - Emergency (Appointments)
  - Compare helper ("Select two records…")
  - "Measured by AI. Ask your clinic if you're unsure." (default AI line, used until doctor review is live)
  - "Measured change only. Ask your clinic about healing." (Comparison result)
  - "Try better lighting…" (Analysis Incomplete, banner)
  - "Leave screen open…" (Analysing, caption)
  - Sign-in privacy line (caption)
- Replaces: `_AIDisclaimerBanner`, the emergency banner inside `appointment_main_screen.dart`.

**C8 `BrandMark`** *(Batch 2 final API, review 11.)*
- Variants: `BrandMarkLayout { stacked /*logo 64 circle + "VerdaSense" headlineMd + optional overline tagline*/, inline /*logo 36 radius lg + "VerdaSense" titleMd, no tagline*/ }`.
- Inputs: `String? tagline`. Used by `stacked` only, shown as a `labelSm` uppercase overline (e.g. "Wound Care Monitoring"). **`inline` has no tagline** (Stitch's 11px "Wound Care AI" is dropped; Stitch difference #8).
- "VerdaSense" is the app name, a constant inside the component, never "HealingVision". It reads as one semantics label, "VerdaSense", and the logo image is excluded.
- Screens: Sign in, Create account (optional), AppTopBar brand variant.
- Replaces: the inline logo `Row` in `AppShell`.
- Note: the logo asset is `assets/icon/healingVision_icon.png`. The file name is not user-facing, so it stays.

### Shell and navigation

**C9 `AppTopBar`** (`PreferredSizeWidget`) *(Batch 3 final API, review 12.)*
- Variants: `AppTopBarVariant { brand, title, detail }`, built with named constructors:
  - `AppTopBar.brand({actions})`: `BrandMark.inline`; Home only.
  - `AppTopBar.title({required title, actions})`: `headlineSm` 20 title on every tab root. **No logo** (Stitch difference #1).
  - `AppTopBar.detail({required title, subtitle, onBack, actions})`: back button + `titleMd` 17 title + optional subtitle.
- Subtitle: `bodySm` 14 / `textSecondary`, in the formatter's normal case ("14 Oct 2026, 10:30 AM"), never uppercase (Stitch difference #2). A null subtitle hides the line.
- Back: 48×48, `arrow_back` in `textHeading` (not primary), semantics "Back". `onBack` null → `Navigator.maybePop`.
- Slots: `List<Widget> actions` (e.g. `AppButton.compact` tonal "New wound"; later `AppAvatar`). The bell stays removed (Stitch difference #4).
- Height **64** fixed, white `surface`, 1px bottom `border`, no shadow, blur or scroll tint (Stitch difference #5). Horizontal padding `pageMargin`.
- **Large text:** text scaling inside the bar is capped at **1.3** (`MediaQuery.withClampedTextScaling`), because `preferredSize` can't follow text scale. Title and subtitle are 1 line with ellipsis; the full title stays in semantics; the title is a heading.
- Screens: all, **except ReferenceObjectScreen and BoundingBoxScreen** (see below).
- Replaces: `MyAppBar` (except on the two measurement screens) and AppShell's inline Home bar.
- **`MyAppBar` exception (review 12):** ReferenceObjectScreen and BoundingBoxScreen keep `MyAppBar` at `kToolbarHeight + 1` = 57px, because the app bar height feeds the body size sent as the UI image size (§7). `MyAppBar` is not deleted while they use it. At their restyle it gets token colours and text styles only, with the same `preferredSize`. `geometry_guard_test.dart` fails if either screen's app bar height changes.

**C10 `AppBottomNav`** *(Batch 3 final API, review 12.)*
- Inputs: `List<AppNavItem> items` (`IconData icon`, `IconData activeIcon`, `String label`; 2–5 items, asserted), `int currentIndex` (asserted in range).
- Callbacks: `ValueChanged<int> onSelected`. Tapping the active item still fires it.
- **Generic:** no `AppTab` dependency. The `AppTab` enum (`home, wounds, appointments, profile`) lives in the shell and maps to indices (§6, Batch IA). Enforced by `test/components/import_rules_test.dart`.
- Look: white, 1px top `border`, height 64 + bottom safe area, equal-width items (each ≥ 48×48), icon 24, label `labelSm` 12.
- Active: `activeIcon` + `primary` + w600 label, **no indicator pill** (Stitch difference #6). Inactive: `icon` + `textSecondary` + w500. Not colour alone: filled icon and bolder label.
- Semantics: button, `selected`, "<label>, tab i of n".
- **Large text:** labels capped at 1.3×, 1 line, `FittedBox(scaleDown)`; the full label stays in semantics.
- Screens: App shell. Icons are chosen by the shell in Batch IA (proposed `home`, `healing`, `event`, `person` with filled active versions).
- Replaces: `MainBottomNav` (deleted when the shell is rebuilt after Batch IA).

**C11 `SegmentedControl`** *(Batch 5 final API, review 14.)*
- Variants: `SegmentedStyle { tabs, pill, overlay }`.
  - `tabs` (Latest|Progress|Compare, Upcoming|Past): one look for Stitch's five versions — `surfaceSubtle` track, radius `lg`, padding 4; selected = `surface` fill + `primary` text w600, no shadow; segments 40 high in a 48 track.
  - `pill` (Wound size|Tissue, Outline|Tissue map): rounded track; selected = `primary` / `onPrimary`; icon 18; segments min 40 in a 48 track (fixes Stitch's ~34px pills).
  - `overlay` (Reference's Zoom/Draw, over the photo): dark translucent `scrim` track, `onPrimary` labels, selected `primary`. **Exactly Reference's current measurements** (track padding 4, segment padding 16×8, icon 18, gap 8; label = the theme's inherited `bodyMd` 15px in bold → **46 high**; measured in a test against a copy of Reference's toggle), so the toggle keeps its size; only the child of Reference's `Positioned(top: 20)` changes, so its position is unchanged. **Approved exception to the 48px tap rule** (§7, decision AG).
- Inputs: `List<SegmentOption>` (`String label`, `IconData? icon`, `bool enabled`), `int selectedIndex` (2–3 options, asserted).
- Callbacks: `ValueChanged<int> onChanged`.
- `tabs` / `pill`: `labelMd` 14; `overlay`: `bodyMd` 15 bold (Reference's size). All: one line, ellipsis, never below 14px; full label in semantics ("Progress, tab 2 of 3", selected state). Disabled option: `textDisabled` + "unavailable" in semantics.
- States: selected, unselected, disabled option, 2 or 3 options, long labels.
- Screens: Wound detail, Progress, Latest, Appointments, Reference Zoom/Draw overlay (restyle after Batch 8, §7).
- Replaces: Home's custom `TabBar`, `_ProgressViewToggle`, `_ToggleButton`, the Appointments `TabBar`, Reference `_buildModeButton`.

**C12 `AppSheet`** — modal bottom sheet body. *(Batch 3 final API, review 12.)*
- Helper: `showAppSheet<T>({context, builder, isDismissible = true})` → `showModalBottomSheet` with `isScrollControlled: true`, `useSafeArea: true`.
- Inputs: `String title`, `String? subtitle`, `bool showHandle = true`, `ScrollController? scrollController` (for `DraggableScrollableSheet` pickers later).
- Slots: `Widget child`, `Widget? primaryAction`, `Widget? secondaryAction`. Actions are stacked full width, **primary on top** (Stitch difference #8).
- **Keyboard-safe (review 12):** the sheet pads by `viewInsets.bottom`, so it rises with the keyboard. Title, subtitle, child and actions are one scroll view limited to the height above the keyboard: on small phones it scrolls instead of overflowing, and the focused field stays visible. Actions scroll with the content (a pinned footer would cover the field on a 568px phone). Tested at 320×568 with a 260px keyboard inset.
- Look: radius `sheetTop` **24** (Stitch 28; difference #7), 40×4 handle in `border`, padding `lg` with `xl` at the bottom, title `headlineSm` (heading, names the route), subtitle `bodyMd` / `textSecondary`, action gap `sm`.
- Dismiss: drag, barrier tap, or the secondary "Cancel". No X.
- States: short content, field with helper / error, long scrolling content, keyboard open.
- Screens: Reset password (sign in), Select a wound image (Compare), wound picker (Step 1).
- Replaces: the inline sheet in `home_screen.dart` and the forgot-password `AlertDialog`.

**C13 `AppDialog`** *(Batch 3 final API, review 12.)*
- Variants: `AppDialogTone { standard, success, destructive }`.
- Helper: `showAppDialog<T>({context, builder, barrierDismissible = true})`.
- Inputs: `String title`, `String? message`, `bool showClose = false` (48px X, semantics "Close").
- Slots: `Widget? content` (summary box, text field, checkbox row, long terms), `Widget? primaryAction`, `Widget? secondaryAction`. Actions stacked full width, **primary on top** (Stitch difference #8).
- **Layout (changed while building, review 12):** title + message + content scroll together, with a visible scrollbar; actions are **pinned** at the bottom. The dialog never grows past the screen minus its insets, and rises for the keyboard.
  - The title scrolls with the body instead of staying fixed: at text scale 2.0 a long fixed title plus pinned actions overflowed a 360×640 screen.
  - **While the keyboard is open the actions scroll with the content**, so a field keeps room on small phones (320×568 with a 260px keyboard). The widget tree stays the same shape, so the focused field keeps focus and the keyboard stays open (tested).
- Tones:
  - `standard`: left-aligned.
  - `success`: centred, 56px `surfaceSelected` circle holding a 40px `primary` circle with a check (Stitch difference #9).
  - `destructive`: left-aligned, `IconTile.md` danger `warning_amber` above the title; the confirm is `AppButton.destructive`.
- Look: radius `sheetAll` 24, flat, 1px border, theme `scrim` with no blur (Stitch difference #10), padding `lg`, title `headlineSm`, message `bodyMd` / `textBody`.
- States: info, success (with close X), destructive confirm, form content with keyboard, long scrolling terms, long title.
- **Terms & Medical Disclaimer:** long terms scroll while "Accept & sign up" / "Cancel" stay visible; `barrierDismissible: false`. The checkbox and the primary's enabled state stay in the screen's `StatefulBuilder`; `AppDialog` holds no state.
- Screens: Appointment booked, Cancel appointment, Change password, Terms & Conditions, Add wound type, Reference length, sign-out confirm (if any).
- Replaces: every `AlertDialog` (profile ×3, sign_up, sign_in, upload_main, reference_object, bounding_box ×2, appointment card / details).

### Chips and badges

All chips include an icon **and** a label. Colour is never the only signal.

**C14 `StatusChip`** — generic pill. *(Batch 4 final API, review 13.)*
- Variants: `StatusTone { primary, neutral, success, warning, danger }` (same set as `IconTile`; `info` dropped as a duplicate of `primary`; Stitch's teal maps to `success`) and `ChipSize { sm, md }`.
  - Fills / text: primary `surfaceSelected` / `primaryPressed`; neutral `surfaceSubtle` / `textSecondary`; success `successBg` / `success`; warning `warningBg` / `warning`; danger `dangerBg` / `danger`.
  - **Both sizes use `labelMd` 14 w600** (Stitch uses 11–12px; decision 4 keeps 12px for axes, nav and overlines). `sm` (dense rows): icon 16, padding 8×4, min height 28. `md`: icon 18, padding 10×6, min height 32.
- Inputs: `String label`, `IconData icon` (**required**), `tone`, `size`.
- Pill (`AppRadii.fullAll`), not interactive. Long labels wrap to 2 lines, then ellipsis; the full label stays in semantics.
- Appointment statuses: as `AppointmentCard.statusLook` (8a API) — **Booked** success + `check_circle_outline`, **Today** primary + `today_outlined`, **Past** neutral + `history` (decision AQ: never "Completed"), **Cancelled** neutral + `cancel_outlined`. Shown `sm` and **outlined** (`outlined: true`, decision AQ).
- "AI suggestion": neutral + `auto_awesome` (Stitch had no icon). "Latest" / "Baseline" tags: neutral `sm`.
- States: each tone × size, long label, text scale 2.0.
- Screens: Appointments, Home next appointment, Dressing guidance, Progress rows.
- Replaces: appointment status text in `AppointmentCard`, "UPCOMING • TODAY" text in details.

**C15 `AreaTrendBadge`** *(renamed from `AreaTrendBadge`, decision AF.)*
- Enum: `AreaTrend { decreasing, noClearChange, increasing, notEnoughData }` (component enum; describes what was measured, not healing).
- Mapping (built on `StatusChip`):
  - decreasing → success, `trending_down`, "Getting smaller"
  - noClearChange → warning, `trending_flat`, "No clear change"
  - increasing → danger, `trending_up`, "Getting larger"
  - notEnoughData → neutral, `hourglass_empty`, "Not enough checks yet"
- Inputs: `AreaTrend trend`, `ChipSize size = md`.
- States: all 4 values.
- Screens: Progress trend card (heading **"Wound size trend"**, not "Healing status"); Home hero (Stitch reserves an empty pill slot).
- **Gallery only until the T-c gate** supplies the trend.
- Note: the component only displays the value. `lib/measurement/area_trend_rules.dart` (T-c) computes `MeasuredAreaTrend` (same four values), and `DashboardBloc` maps it 1:1 to the component's `AreaTrend` (decision AF: distinct names, no import prefix needed). The component never imports `lib/measurement/`. The rule never compares just the last two checks (§6 Progress).

**C16 `ReviewChip`** *(Batch 4 final API, review 13.)*
- Enum: `ReviewStatus { reviewed, awaitingReview }`.
- Inputs: `ReviewStatus status`, `String? doctorName`, `ChipSize size = sm`.
- Output:
  - reviewed → success, `verified`, "Reviewed · Dr. <display name>" via `formatDoctorName`; just "Reviewed" when it returns null.
  - awaitingReview → warning, `schedule`, "Awaiting review".
- The review **date** ("Reviewed 7 Oct") is shown by `DoctorNoteCard`'s byline (Batch 6), not the chip.
- States: reviewed with name, reviewed without name, awaiting review.
- Screens: Progress check rows, Latest, Doctor note card, Dressing guidance (clinicApproved).
- Replaces: the **colour-only amber dot** on Stitch check-row thumbnails (Stitch difference #6).
- Note: until the backend supports doctor review, screens pass `awaitingReview`.

**C17 `AreaDeltaChip`** *(Batch 4 final API, review 13.)*
- **Updated (decision AN):** the value reads in words with no sign, "2.1 cm² smaller" / "4.0% larger" (with the arrow icon), "approx." prefix for box-based changes; the chip style has a 1px outline in its tone (`StatusChip.borderFor`). Screens pass the suffix "since 7 Oct" (`formatDateCompact`: year only when not the current year).
- Variants: `DeltaUnit { cm2, px2, percent }` (`px2` added for checks without a scale; not in Stitch) and `DeltaStyle { chip /*tinted pill*/, inline /*no fill, for list rows*/ }`.
- Inputs: `double? delta`, `unit`, `style`, `String? suffix` (e.g. "since 7 Oct 2026", "overall").
- **One pattern** (Stitch showed four): arrow icon + signed value, always with the U+2212 minus sign; no extra "↓" glyph; optional suffix in `textSecondary` (inside the chip; wraps below at large text).
  - negative → success, `arrow_downward`, "−2.1 cm²"
  - positive → danger, `arrow_upward`, "+1.3 cm²"
  - rounds to zero → neutral, `trending_flat`, "No change"
  - `null` → neutral, `remove`, "—" (missing number; not in Stitch)
- Values via `formatSignedArea` (cm² / px²) and `formatPercent` (%).
- **Semantics in words:** "Area 2.1 cm² smaller since 7 Oct 2026", "… larger …", "No change" — arrow, sign and words, never colour alone.
- `inline`: colour on the icon and value only.
- States: negative, positive, zero, not available, each unit, both styles, with / without suffix, long suffix.
- Screens: Home wound card, Latest metric card, Progress chart header, Progress check rows, Comparison result delta card, Compare history rows.
- Replaces: `'Size change: x%'` text in `_ComparisonsPreview` and `_ComparisonCard`.

**C18 `SelectChip`** — selectable chip / slot. *(Batch 8a: min 48px tall; selected = primary fill + check icon; disabled = strikethrough + `block` icon, read "<label>, unavailable"; also used for the appointment type "In clinic" / "Video call".)*
- Inputs: `String label`, `bool selected`, `bool enabled`, `IconData? icon`.
- Callbacks: `VoidCallback? onTap`.
- States: unselected, selected (primary fill + check icon), disabled/taken (strikethrough + `block` icon; not colour alone), long label.
- Screens: Book appointment time slots; wound-site picker chip on Step 1 (`location_on` + dropdown arrow).
- Replaces: slot buttons in `_buildSlotsGrid`, `_WoundTypeSelector` chips (dashboard; site selection now happens through the Wounds tab), the wound category `DropdownButtonFormField` on Upload.

### Content building blocks

**C19 `AppAvatar`** *(Batch 5 final API, review 14.)*
- Variants: `AvatarSize { sm /*40*/, lg /*80*/ }`.
- Inputs: `String? name` (initials via `initialsOf`), `ImageProvider? image`, `String? semanticLabel`.
- Callbacks: `VoidCallback? onTap` (48px tap area, e.g. top bar → Profile), `VoidCallback? onChangePhoto` (lg only: 28px camera badge, 48px tap area, "Change profile photo").
- Fallbacks: photo → initials (`surfaceSelected` / `primaryPressed`) → `person` icon when there's no name; image load error → initials / icon.
- **No path-based caching:** profile photos are saved to a fixed path with upsert, so a cache key from the path alone would show an old photo after a change. AppAvatar takes a plain `ImageProvider` and never sets a cache key; if a screen adds one later it must include an update timestamp (decision AG).
- States: initials, image, image error, no name, tappable, with badge.
- Screens: AppTopBar actions, Profile header.

**C20 `ListRow`** + **`ListRowGroup`** *(Batch 5 final API, review 14.)*
- Inputs: `String title`, `String? subtitle`, `String? value` (right-aligned, e.g. "+60 12-345 6789"), `Widget? leading` (slot: `Icon`, `IconTile`, `WoundThumbnail`), `bool? showChevron` (default: shown when `onTap` is set), `bool destructive`, `bool enabled`.
- Callbacks: `VoidCallback? onTap`.
- Min height 52. Title and subtitle up to 2 lines; at large text the value wraps under the title (never truncated).
- Destructive: `danger` text and icon, left-aligned (Profile decides between this and `AppButton.destructive` for Sign out).
- `ListRowGroup(children)`: an `AppCard` with inset dividers for Profile-style groups; the group heading stays an overline `SectionHeader`.
- States: default, pressed, disabled, destructive, long title / subtitle / value.
- Screens: Profile (all rows, sign out), Upload Step 1 capture options, Compare "Past comparisons", Comparison history, wound picker sheet.

**C21 `WoundThumbnail`** *(Batch 5 final API, review 14.)*
- Variants: `ThumbSize { md /*48*/, lg /*56*/ }` (`sm` 44 removed in 7d: unused since the Compare rebuild).
- Inputs: `String? imageUrl`, `String semanticLabel` (required), `String? cacheKey`.
- Look: radius `lg`, 1px `border`. No decorative "AI" badge or grid (Stitch Home).
- States: loading (`surfaceSubtle` + spinner), loaded, error (`broken_image`), no image (`image` icon). (Hidden-photo blur dropped along with "Hide wound photos".)
- **`cacheKey` (decision AG):** signed URLs change on every load, so the cache never hits; screens pass the image's **storage path** as the key instead. Only for paths that are **never re-uploaded** (wound images are new files per check). Never use it for files saved to a fixed path with upsert (profile photos).
- The stacked pair in Compare rows (two thumbnails with a white ring) belongs to the Compare rebuild (Batch 7).
- Screens: Home wound card, Wounds rows, check rows, compare rows, wound picker sheet.

**C22 `StatTile`** — label/value pair. *(Batch 8a: `value?` (null → "—", read "not available"), `label?` overline, `detail?` second line, `icon?` + `tone`, `trailing`; one screen-reader node.)*
- Inputs: `String label` (overline), `String value`, `IconData? icon`, `StatusTone? tone`.
- Slots: `Widget? trailing`.
- States: normal, value not available ("—").
- Screens: Progress-Tissue KPI strip (Latest check / Granulation / Change vs baseline), Booked dialog summary rows, Appointment details (theme-only screen).
- Replaces: `_StatChip` (wound_history), as long as the layout stays the same.

**C23 `StepProgressHeader`** *(built in upload b1, decision AU: on Step 1 and Analyse; Set scale and Mark use the `MyAppBar` subtitle instead.)*
- Inputs: `int step`, `int totalSteps`, `String stepLabel` (e.g. "Mark the wound").
- States: first, middle, last step.
- Flow (decided): 4 steps. **1 Choose → 2 Set scale → 3 Mark → 4 Analyse.**
- Screens: Upload Step 1 (1/4), Reference object (2/4, only above or below the image area per §7), Mark the wound (3/4, same limit), Analysing (4/4).

### Domain components

**C24 `MetricValue`** — wound-area value block. *(Batch 6 final API, review 20, decision AM.)*
- Variants: `MetricSize { large /*metricDisplay*/, medium /*titleMd*/ }`, `MeasurementState { calibrated, uncalibrated, notAvailable }`, `AreaMethod { boundingBox, mask }`.
- Inputs: `String? label`, `double? value`, **`required MeasurementState state`**, **`required AreaMethod method`** (no default, so a missed value can't show box area as exact), `MetricSize size`, `bool loading`.
- Slots: `Widget? trailing` (`AreaDeltaChip`; wraps under the number at large text), `Widget? footer`.
- States: calibrated "18.4 cm²" (number `metricDisplay`, unit `titleMd` `textSecondary`); `boundingBox` adds an info icon + caption **"Approx., from the box you drew"** under the number (no prefix on the big number; spoken "approximately 18.4 cm², from the box you drew"); uncalibrated "1,240 px²" + info icon + "No scale set"; not available "—" + "Not measured"; loading placeholder.
- Screens: Home wound card (6b), Progress, Latest, Comparison result. The screen maps `AreaSource` → `AreaMethod`.

**C25 `WoundSizeChart`** (fl_chart `LineChart`). *(Batch 6 final API, review 20, decision AM.)*
- Variants: `ChartVariant { full, sparkline }`.
- Inputs: `List<ChartPoint>` (`DateTime date`, `double value`, **`required bool approximate`**), `MeasurementState state` (one unit per chart; the screen passes only the latest check's unit), `bool loading`.
- Callbacks: `ValueChanged<int>? onPointTap`. Ephemeral state: the touched point / tooltip only.
- **x-axis by real date** (elapsed time, so uneven gaps between checks show as uneven), **y-axis from 0** (so small changes aren't exaggerated).
- **Axes (gallery review):** y-axis on a **nice step** (1 / 2 / 2.5 / 5 × 10ⁿ, about 4 intervals), **top strictly above the highest value**, every label with the same decimals (0, or 1 for 2.5-type steps); the **unit (cm² / px²) shown above the y-axis**. x-axis labels: first and last dates only, kept inside the chart (first left-aligned, last right-aligned), reserved space sized from the measured label text. **Axis labels capped at text scale 1.5** (reference marks; the Latest line, tooltips and summary scale fully). Horizontal padding so edge dots aren't clipped. The Latest line uses no-break spaces inside the value and the date.
- **Method change:** a thin dotted vertical divider half-way between the checks where the method changes; the most recent one is labelled "Measured differently from here" (12px, on the side with more room); the summary adds "measured differently from <date>".
- **full:** the "Latest: …" label includes "approx." when the latest check is box-based; every run (consecutive points with the same `approximate`) is its own line, never joined; **box runs dashed**, with a one-line key **"Dashed: approx., from the box you drew"** when any box run is shown; a single-point run still shows its dot. Latest point bigger **and** value-labelled (≥14px); tooltip date + value ("approx." for box). Axis labels `labelSm` 12px. No gradient: a **flat `chartFill` tint under solid runs**, dashed runs unfilled (decision AN). Line `primary`.
- **sparkline:** y-axis fitted to the run's values but **never narrower than 20% of the run's mean, centred on the data**, so changes under the ±10% trend threshold look nearly flat and can't contradict the badge; **only the latest run** (the latest check's method); first / last value labels (≥12px) and the semantics summary describe that run only; hidden by the screen with fewer than 2 points in that run.
- States: 0 points "No checks yet"; 1 point + "Add another check to see a trend"; px² axis + caption; loading.
- Semantics: one summary ("Wound size chart, 5 checks, from 23.2 cm² on 16 Sep to 18.4 cm² on 14 Oct"); the drawing is excluded.
- Screens: Progress (full), Home wound card (sparkline).

**C26 `TissueCompositionBar`**
- Variants: `TissueBarVariant { full /*bar 16px + TissueLegend with %*/, compact /*row: date + Latest/Baseline tag + bar + "78% healthy"*/ }`.
- Inputs: `double granulationPercent`, `double sloughPercent`, `double necroticPercent`, `TissueDataState state`, `String? dateLabel`, `Widget? tag`, `bool initiallyExpanded = false`.
- **No ephemeral state** (decision AO): the compact row shows all three percentages, so there's nothing to expand.
- Enum: `TissueDataState { normal, notAvailable }` (decision AO: `bestK == 1` is a real single-tissue result, not low confidence).
- States:
  - **normal:** stacked bar plus a legend or breakdown with % for all three types
  - **not available** (`TissueComposition == null`): no bar; `help_outline` icon + "Tissue breakdown isn't available for this check." (not in Stitch; the common case, worded neutrally)
  - segment under 8% wide: no in-bar text, value shown in the legend only
- No in-bar labels under 14px; Stitch uses 9–10px in-bar labels.
- Screens: Latest / Tissue map (full), Progress-Tissue trajectory (compact list), Comparison result (full ×2, optional).
- Mapping: the screen maps `TissueComposition?` to (`3 doubles`, `TissueDataState`); `null` → `notAvailable`. Colours, outlines, slivers and rounding: decision AO.
- Replaces: `_TissueTimeline` (dashboard), the tissue part of `_TissueBreakdownSection`.

**C27 `TissueLegend`** and **`LegendItem`**
- `LegendItem`:
  - Inputs: `Color swatch` (from the token), `String label`, `String? description`, `String? value`.
  - Variants: `SwatchShape { dot, square }`.
- `TissueLegend`:
  - Inputs: `bool showPercentages`, `double? granulation`, `double? slough`, `double? necrotic`, `Axis direction`.
  - Fixed labels: "Healthy (granulation)", "Slough (yellow, soft)", "Dead tissue (necrotic)".
  - Note: Stitch uses "Granulation – healthy red tissue" etc. **instead**.
- States: with %, without % (tissue map / comparison maps), horizontal compact, vertical.
- **Placement (decided):** on phones the legend goes **above or below** the image, never beside it. The labels ("Healthy (granulation)", "Slough (yellow, soft)", "Dead tissue (necrotic)") are too long for a side column. Labels wrap; they never ellipsise or overflow.
  - Found in the Batch 0 check: the old side-by-side legend on Analysis → Tissue Breakdown overflowed by 0.5px with just "Granulation" in Inter.
  - The gallery shows the legend under the longest labels at 360px width.
- Screens: Latest tissue map, Progress-Tissue, Comparison result (tissue maps + overlay legend via `LegendItem` with Healed area / Remaining wound).
- Replaces: `_TissueLegendDot` (dashboard), `_TissueLabel` (analysis), `_LegendItem` (comparison).

**C28 `WoundImageFrame`**
- **cacheKey (decision AO):** used for all three wound images (original photo, overlay, tissue map), each key including the stored file name. **Any feature that rewrites an overlay or tissue-map file must change its key**, or the old image keeps showing.
- Inputs: `String? imageUrl` **or** `ImageProvider? image` (for the composited overlay), `double aspectRatio` (default 4/3), `String? cornerLabel` (e.g. "A · 16 Sep"), `String semanticLabel`.
- Callbacks: `VoidCallback? onTap` (open viewer).
- Slots: `Widget? overlay`, `Widget? caption`.
- States: loading, loaded, error, no image, long caption.
- Screens: Latest (Outline / Tissue map), Comparison result (A/B photos, tissue maps, overlay), Compare record slots.
- Replaces: the image part of `_ImageAnalysisSection`, `_WoundDisplayItem`, `_TissueDisplayItem`, the `_OverlayViewSection` image, the image part of `_LatestWoundCard`.

**C29 `FullScreenImageViewer`** — page widget.
- Inputs: `String? imageUrl` **or** `ImageProvider? image`, `String heroTag`, `String? title`.
- States: loading, loaded (pinch zoom), error.
- Screens: Latest, Progress rows, Comparison result, Past records Wound history (8 call sites today).
- Replaces: `FullScreenImageViewer` (currently a public class inside `analysis_results_screen.dart`) and `_OverlayFullScreenViewer` (comparison).

**C30 `CheckListRow`** — one wound check in a history list. *(Batch 6 final API, review 20, decision AM.)*
- **Built on `ListRow`** (leading `WoundThumbnail.md` with `cacheKey`, title = date, subtitle = time, trailing = area + change; `ListRow` gains a `trailing` widget slot and a `footer` slot for this).
- Inputs: `String? thumbnailUrl`, `String? cacheKey`, `DateTime capturedAt`, `double? area`, `MeasurementState measurement`, **`required bool approximate`**, `double? delta`, `bool deltaApproximate`, `bool isBaseline`, `ReviewStatus? review`.
- Callbacks: `VoidCallback onTap`. Slot: `Widget? trailing` override.
- Area text with "approx." prefix when box-based; `AreaDeltaChip.inline` under it; "Baseline" for the oldest check (no change). `ReviewChip` sm in the footer (not Stitch's colour-only dot). One button per row, read once.
- **Rule for screens (Progress):** a check's change compares with the previous check measured the same way and in the same unit; **the first check after a method change shows no change and no "Baseline"**.
- Screens: Progress (after 6b), Wound history (theme pass after Batch 7).

**C31 `DoctorNoteCard`** *(Batch 6, review 20, decision AM; **on screens since Stage 8, decision AW**.)*
- **Used on Latest (that check's note) and Progress (the wound's newest check with a note) since Stage 8 (AW).** Before that it was gallery only. The "no note yet" state is **dropped for now** (it implies a review service the app doesn't offer), and with it `DoctorNoteScope`.
- Inputs: `required String noteText`, `String? doctorName` (formatDoctorName), `DateTime? notedAt`.
- Look: `IconTile(medical_services_outlined)`, "From your clinic" with `ReviewChip(reviewed)` **under the title** (beside it overflowed at 360pt, text scale 2.0), note `bodyMd` (not italic), byline "Dr. <name> · <date>" (date only without a name; hidden without both). Ephemeral: "Show more" / "Show less" after 6 lines.

**C32 `AppointmentCard`** *(8c, decision AQ: status `past` replaces `completed`; list line "Thu · 10:30 AM" beside the badge; in-clinic list cards add the address; chip outlined.)* *(Batch 8a final API, decision AP: enums `AppointmentCardStatus` / `AppointmentCardType` (the BLoC already has `AppointmentStatus`); inputs `start`, `status`, `type` (`inClinic` / `video`, screen maps missing → `inClinic`), `clinicName?`, `location?` (in clinic only), `note?` (e.g. "The link is in your calendar invite."), `actions` slot, `onTap`; status and type are label + icon; details are one screen-reader node, actions separate; the status chip moves under the details above text scale 1.3. The bullets below are the original plan.)*
- Variants: `AppointmentCardVariant { list /*date badge + weekday/time + clinic + status*/, highlight /*Home "Next appointment": icon tile header, date-time row, location row*/ }`.
- Enum: `AppointmentStatus { booked, today, completed, cancelled }` (component-side enum; the screen maps from the entity).
- Inputs: `DateTime start`, `String clinicName`, `String? location`, `AppointmentStatus status`. No online/in-person variant yet: every booking gets a Meet link, so `meetLink` can't tell them apart. An `isOnline` input is added only once an explicit appointment-type field exists (backlog).
- Callbacks: `VoidCallback? onTap`.
- Slots: `Widget? actions` (row of `AppButton.text`: Directions / Reschedule / Cancel, or Call clinic).
- States: booked, today (not in Stitch), completed, cancelled (not in Stitch), with or without actions, long clinic name.
- Screens: Appointments (Upcoming, Past), Home.
- Replaces: `lib/screens/appointment/widgets/appointment_card.dart`. That file currently takes the entity and launches url_launcher itself; launching moves to the screen callbacks.

### Screen widgets (single-feature, not shared)

| Widget | Location | Built from | Replaces |
|---|---|---|---|
| `GreetingCard` | `home/widgets/` | AppCard (flat, no gradient) + text + optional AreaTrendBadge | `_GreetingHeader` |
| `WoundSummaryCard` (carousel item) | `home/widgets/` | AppCard, IconTile, WoundThumbnail, MetricValue, AreaDeltaChip, WoundSizeChart.sparkline | `_RecordsPreview` |
| `WoundSiteListCard` | `wounds/widgets/` | AppCard, WoundImageFrame 16:10, last-check date, latest MetricValue (medium), chevron. **No status chip** (dropped). | `_WoundRecordCard` folder look |
| `AreaTrendCard` | `wound_detail/widgets/` | AppCard (flat, no gradient), heading **"Wound size trend"** (not "Healing status"; decision AF), AreaTrendBadge (4 states), a one-line basis such as "Compared with 21 Sep 2026" or "Need 2 scaled checks at least 2 weeks apart". **No "Next photo due"** (dropped). | — (new) |
| `DressingGuidanceCard` | `analysis/widgets/` | AppCard, IconTile, StatusChip, ReviewChip. Inputs: `String? suggestion`, `ReviewStatus? reviewStatus`, `String? doctorName`. 3 states, see below. | `_AIDressingRecommendationSection` |
| `RecordSlotCard` | `comparison/widgets/` | AppCard (dashed when empty), WoundImageFrame, StatusChip("Record A") | `_WoundSelectionCard` ×2 (home, compare_progress) |
| `CalendarMonthGrid` | `appointment/widgets/` | **Built in 8d as a plain Flutter month grid (decision AR), not `table_calendar`**: table_calendar 3.0.9 wraps each day in `Semantics(excludeSemantics)` with a date label only, so "unavailable" / selected can't be announced. Days outside today…+90 get `textDisabled` + "unavailable" and no tap; today has a ring + "today". Rows ≥48pt, whole cell tappable; width is 1/7 of the card (~44pt on SE, exception in AR). Day numbers scale ≤1.5×. | `showDatePicker` in Book |
| `TimeSlotGrid` | `appointment/widgets/` | SelectChip grid (3 columns; 2 or 1 at large text) of **free times only** + StateView (no date / loading / empty / error). Built in 8d. | `_buildSlotsGrid` |
| `ProcessingStepList` | **`lib/components/`** (moved 20 Nov 2026: used by Analyse and the recommendation stages, PR #1) | Rows with done (check_circle) / active (spinner) / pending (hourglass) icon + text. **Indeterminate (decided):** no percentage and no progress bar. In the gallery. | — (new) |
| `CaptureTipsList` | `upload/widgets/` | IconTile sm + title + description rows | `_TipsCard` |
| `PasswordRuleChecklist` | `auth/widgets/` | Rows: met = `check_circle` + success text; unmet = `radio_button_unchecked` + secondary text | sign-up inline rule list |
| `ChangePasswordDialog` | `profile/widgets/` | AppDialog + AppTextField (stateful because it owns controllers) | `_ChangePasswordDialog` |
| `ShutterButton` | `upload/widgets/` | Restyle only | `_ShutterButton` |

**`DressingGuidanceCard` states (decided).** This is a screen widget. The card is **kept**.

The enum `DressingGuidanceState { noGuidance, aiSuggestion, clinicApproved }` is derived inside the widget from its plain inputs:
- `noGuidance`: when `suggestion == null`. The card shows "Dressing guidance isn't available for this check yet." No fake content, no chip.
- `aiSuggestion`: when there is a suggestion and the check is not reviewed. The card shows:
  - `StatusChip(info, Icons.auto_awesome, "AI suggestion")`
  - the suggestion text
  - the fixed line "Check with your clinic before changing your dressing."
- `clinicApproved`: when there is a suggestion and `reviewStatus == reviewed`. The card shows:
  - `ReviewChip(reviewed, doctorName)`
  - the suggestion text
  - "Approved by Dr. <display name>". With no name, just "Approved by your clinic".
  - The safety line is dropped.

There is **no data source yet** (§6 Latest), so today it always renders `noGuidance`. Gallery shows all three states plus a long suggestion.

Sections, which are inline compositions and not widgets: profile groups (SectionHeader.overline + AppCard + ListRows + dividers), Comparison delta card, Comparison overlay section, Progress-Tissue KPI strip (3 × StatTile), Booked dialog summary.

---

## 4. Design-rule conflicts in Stitch

### 4a. Colour used alone for status
1. Progress check rows (both toggles): an **amber dot** on the 14 Oct thumbnail with no label. It probably means "awaiting review". → `ReviewChip`.
2. Notification bell **red / blue dot** (Home, Wounds, Appointments, Profile headers) means "unread" by colour only. There is no notifications feature. **Resolved: bell removed** (decided). The current AppShell bell with its red dot is removed too.
3. Tissue stacked bars: the necrotic 4% / 8% segments have **no label**, and segment meaning relies on colour plus 9–10px text. → Legend with % is always visible, plus an accessible text summary.
4. "−29.2% overall" (Progress), "−20.7% total" (Home), "−29.2%" (Comparison) are green or teal text with **no icon**. → `AreaDeltaChip`.
5. Wound status chips "Active" / "Monitored" / "Healed" (My Wounds) have labels but no icon. **Resolved: wound status dropped** (decided). My Wounds shows one flat list. The "Active monitoring" / "Past / healed" split is dropped too.
6. Home "Stable closure" is green text only.
7. Book appointment: past days use `#C3C6D7` on white (~1.7:1). They read as disabled by low contrast only. → `textDisabled` plus a semantics "unavailable" label.
8. Create account password checklist shows only the "met" state. The unmet state is undefined (risk of colour-only).

### 4b. Text under 14px

| Size | Where |
|---|---|
| 9–10px | In-bar tissue %, Home sparkline value labels, "Latest" / "Baseline" tags, "Marker" badge (Analysing) |
| 10.5–11.5px | Tissue KPI labels, trajectory "gran" labels, legend labels |
| 11px (`label-sm`) | Status chips, all overlines, bottom-nav labels, "Latest check: 14 Oct 2026", "since 7 Oct 2026", "Dr. Saw · 15 Oct 2026", step indicator, chart axes, "Wound Care AI" tagline, reset sheet field label, "Try better lighting…" |
| 12px | Sign-in field labels and "Forgot password?", Home card subtitles ("Post-surgical incision", "AI measured"), Home "Message team" / "Call clinic", "Book one", reset sheet helper, booked-dialog sub-rows, "Improving" pill, "−29.2% overall" chip |
| 13px (`body-sm` / `label-md`) | Most secondary text, all tab labels, Book "Confirm booking" and Mark "Retake / Analyse" button labels, calendar day numbers, check-row times, disclaimers, Step 1 option subtitles |

### 4c. Values not in the token set
- **Colours:**
  - Tailwind `slate-*` (300–950), `emerald-*` (50–700), `#15803D`, `#16A34A`, `#F0FDF4`, `#BBF7D0`, `#86EFAC`
  - `teal-*` / `#0D9488`, `red-500 #EF4444`, `amber-*`, `blue-50..800`
  - Backgrounds and scrims: `#F4F6FC`, `#E6ECF8`, `#EDF2FE`, `#0B1329`
- **Radii:** 6, 16, 20, 24, 28.
- **Font sizes:** 9, 10, 10.5, 11.5, 13.5, 18, 19px. Weight 800.
- **Heights:** 44, 52, 54px buttons; 32–36px chips and links used as buttons.
- **Effects:** shadows (`shadow-xs` … `shadow-2xl`), `backdrop-blur-xl`, gradients (Home hero, Progress healing card, chart area fill).

### 4d. Same component styled differently across screens

| Component | Variations seen |
|---|---|
| Top app bar | 5 versions: brand bar (white + border); "Wounds" title bar with "New wound" button; logo + title (Appointments, Profile); detail bar with title at 19px bold / `title-md` / `headline-sm`. Back icon is `arrow_back` or `arrow_back_ios_new`, and is primary-coloured on Analysis Result. |
| Bottom nav | 3 versions: icons `calendar_month` / `calendar_today` / `calendar_clock`, `person` / `account_circle`; white + border vs translucent blur; label weight differs. |
| Latest / Progress / Compare tabs | 5 versions: track `#E6ECF8` / `surface-container-low` / `surface-container`; radius 16 vs 12; label 15px vs 13px; active text primary vs on-surface. |
| Cards | rounded-2xl + border + shadow (Home); rounded-[20px] + border (Progress); rounded-xl with no border (Analysis, Comparison, Profile, Appointments). |
| Primary button | h48 / 14px (Sign in); h50 / 17px (Create account, Retake); h52–54 rounded-2xl with shadow (Home); h44 / 13px (Booked dialog); 13px label (Book, Analyse). |
| Area delta | 4 versions: Home `rounded-md` pill with "↓" glyph; Analysis teal chip with **both** a `trending_down` icon and a "↓" glyph; Comparison teal chip with no sign; Progress rows green inline with an arrow icon. |
| Doctor note | Progress: icon tile + "From your clinic" + "Dr. Lee · Reviewed 7 Oct" + italic quote. Latest: "Note from your clinic" + plain body + "Dr. Saw · 15 Oct 2026". |
| Dressing guidance | `title-md` vs 18px title; chip colours differ. |
| Tissue colours | 3 palettes: `#EF4444 / #FBBF24 / #1E293B` (Progress), `#BA1A1A / #EAB308 / #1D3052` (Comparison), `error / amber-500 / inverse-surface` (Tissue map). |
| Inputs | Sign in: uppercase 12px bold labels, `#E2E8F0` border. Create account: 13px sentence-case labels, `#CBD5E1` border. Reset sheet: `slate-50` fill, 11px label. |
| Step progress | 6px vs 4px bar; label 11px vs 12px. |
| Dates / times | "09:45 AM" vs "9:00 AM" vs "2:00PM"; "14 OCT 2026, 10:30 AM" (uppercase) vs "14 Oct 2026, 10:12 AM"; "16 Sep **Vs** 14 Oct 2026". Title Case vs sentence case: "Book Appointment", "Review And Submit", "Left Leg" vs "Left leg". |

### 4e. Other rule conflicts
- **"HealingVision" in the HTML:** `<title>` on several screens, and the Profile logo `alt="HealingVision Mascot"`. These must not carry over.
- **Copy not backed by the app.** Decided: rewrite or drop all of it.

  | Stitch copy | Decision |
  |---|---|
  | "Optical segmentation validated by attending clinician" | **Rewrite** → "Measured by AI. Ask your clinic if you're unsure." |
  | "Your clinic reviews every check" | **Rewrite** → "Measured by AI. Ask your clinic if you're unsure." Allowed only once doctor review is live (gate on a single flag/constant, e.g. `kDoctorReviewLive = false`). |
  | "Clinical model v4.2" | **Drop** |
  | "Verified & calibrated" | **Rewrite** → "Scale set" (only when `pixelsPerCm != null`); otherwise the uncalibrated state "No scale set" |
  | "Calibration 2×2cm Locked" | **Rewrite** → "Scale: 1 cm = N px" (existing reference pill) |
  | "Target: 4.2 × 2.6 cm" live box size | **Drop** (no live cm measurement during drawing) |
  | fixed "62%" analysis progress | **Drop** (indeterminate steps) |
  | "All delta measurements include standard spatial calibration markers…" | **Rewrite** → "Changes are measured from your photos. Ask your clinic about healing." |
  | "Hospital Email or MRN" | **Rewrite** → "Email" |
  | "clinical green scale card" | **Rewrite** → "a ruler or an object of known length" |
  | "Evaluating surgical site margins and tissue balance" | **Rewrite** → "Measuring the wound" |
  | "Dr. Saw" in a calendar toast | **Drop** (no doctor assigned at booking) |
  | "Healthy healing" / "Stable closure" on Home | **Drop**; replaced by `AreaTrendBadge` |
- **Bounding box instruction:** Stitch says "Drag the box so it covers the whole wound." It must say to draw the box **slightly larger than the wound**.
- **Density cap (max 4 blocks):** exceeded on Progress (tabs, toggle, status, note, chart, history), Home returning (hero, carousel, CTA, appointment, plus header), and Latest. **Accepted for scrolling screens** (decided). The cap still applies to the first viewport of non-scrolling screens and dialogs.
- **One primary action per screen:** Booked dialog has primary "Done" plus a filled-looking "Add to calendar" → "Add to calendar" becomes `AppButton(secondary)`. My Wounds has "New wound" in the header; with no centre camera this is now the Wounds tab's entry to capture, so it stays as a top-bar action (`AppButton.compact` tonal).
- **Touch targets under 48px:** calendar day cells (36), "Change" link on Record A, "Capture now", "Book one", pill toggles (~34), Directions / Reschedule / Cancel text buttons (~32), Home "Message team" / "Call clinic" (44).
- **Features in Stitch with no backend.** Decided:
  - **Removed:** notifications bell, "Message team", "Hide wound photos", "Data and privacy", "Next photo due", wound status / discharged date, live upload progress.
  - **Kept:** "Add to calendar" (exists via `add_2_calendar`); dressing guidance card, which honestly shows `noGuidance` until a source exists.

---

## 5. Existing widget mapping

### `lib/components/` (current)

| Widget | Decision |
|---|---|
| `ActionCard` | **replace** with `ListRow` (+ `IconTile`). Upload Step 1 options; Home quick action becomes an `AppButton`. Then delete. |
| `ConfirmButton` | **replace** with `AppButton(primary)`, then delete |
| `MainBottomNav` | **replace** with `AppBottomNav`, then delete |
| `MyAppBar` | **replace** with `AppTopBar` everywhere **except ReferenceObject / BoundingBox**, which keep it at 57px with a token restyle (review 12, C9). Not deleted while they use it. |
| `MyTextField` | **replace** with `AppTextField`; deleted after the Auth rebuild (only the three auth screens use it) |
| `components.dart` | **create** (barrel export) |

### `lib/widgets/` vs `lib/components/` overlap

| Widget | Decision |
|---|---|
| `DualCornerGradientBackground` | **Deleted** (`23fe7b1`) |
| `GradientCircle` | **Deleted** (`23fe7b1`) |
| `lib/widgets/` folder | **Deleted** (`23fe7b1`) |
| `lib/theme/app_gradients.dart` | **delete** after AppShell, `book_appointment_screen.dart` and `appointment_details_screen.dart` stop using it. Replaced by `app_colors.dart`, `app_typography.dart`, `app_spacing.dart`, `app_radii.dart`, `app_theme.dart`. |
| `ThemeData` inline in `app_view.dart` | **move** to `lib/theme/app_theme.dart` |

### Private widgets in screens (duplicates marked ⧉)

| File → widget | Decision |
|---|---|
| home → `_GreetingHeader` | replace with screen widget `GreetingCard` |
| home → `_SectionTitle` ⧉ | replace with `SectionHeader` |
| home → `_SectionHeader` ⧉ | replace with `SectionHeader(onAction)` |
| home → `_QuickActionCard` | replace with `AppButton(primary, leading: camera)` "New wound check" |
| home → `_PlaceholderPanel` ⧉ | replace with `StateView(empty / error, inline)` |
| home → `_LoadingPanel` ⧉ | replace with `StateView(loading, inline)` |
| home → `_RecordsPreview` | replace with screen widget `WoundSummaryCard` carousel (grouping logic moves out, §6) |
| home → `_ComparisonsPreview` | **delete** from Home (decided). Past comparisons live only on the Compare tab as `ListRow` items. |
| home → `_WoundSelectionCard` ⧉ | replace with screen widget `RecordSlotCard` |
| home → wound-picker bottom sheet | replace with `AppSheet` + `ListRow` + `WoundThumbnail` |
| compare_progress → whole screen incl. `_WoundSelectionCard` ⧉ and its sheet ⧉ | **Deleted** (`23fe7b1`) |
| dashboard → `_WoundTypeSelector` | **delete**. Wound selection happens on the Wounds tab, which opens the detail container for one site. |
| dashboard → `_SectionHeader` ⧉ | replace with `SectionHeader` |
| dashboard → `_EmptyDashboard`, `_EmptyCard`, `_FailureView` | replace with `StateView` |
| dashboard → `_WoundAreaChart` | replace with `WoundSizeChart(full)` |
| dashboard → `_TissueTimeline` | replace with `TissueCompositionBar.compact` list |
| dashboard → `_TissueLegendDot` ⧉ | replace with `TissueLegend` |
| dashboard → `_TissueThumbnail` | replace with `WoundThumbnail` |
| dashboard → `_LatestWoundCard` | replace with `MetricValue` + `WoundImageFrame` (Latest tab) |
| wound_history → `_WoundHistoryCard` ⧉ | replace with `CheckListRow` if the layout stays the same (theme-only screen) |
| wound_history → `_StatChip` | replace with `StatTile` if the layout stays the same |
| wound_history → `_calculateArea` ⧉ | replace with the extracted `lib/measurement/` helper (Batch T), so values match Progress exactly |
| wound_history → `MyAppBar`, empty-state `Center` | replace with `AppTopBar.detail` and `StateView(empty, fullPage)` |
| analysis → `_AIDisclaimerBanner` | replace with `InfoBanner(neutral)` |
| analysis → `_SectionTitle` ⧉ | replace with `SectionHeader` |
| analysis → `_ImageAnalysisSection` | replace with `SegmentedControl(pill)` + `WoundImageFrame` |
| analysis → `_TissueBreakdownSection` | replace with `WoundImageFrame` + `TissueCompositionBar(full)` |
| analysis → `_TissueLabel` ⧉ | replace with `TissueLegend` |
| analysis → `_AIDressingRecommendationSection` | replace with screen widget `DressingGuidanceCard` (3 states; renders `noGuidance` until a data source exists) |
| analysis → `_DoctorsNoteSection` | replace with `DoctorNoteCard` |
| analysis → `_ProgressViewToggle`, `_ToggleButton` | replace with `SegmentedControl(pill)` |
| analysis → `_ProgressHistorySection` | replace with a section of `CheckListRow`s + `StateView` (moves to Progress tab) |
| analysis → `_ProgressHistoryItem` ⧉ | replace with `CheckListRow` |
| analysis → `_LoadingPanel` ⧉, `_PlaceholderPanel` ⧉ | replace with `StateView` |
| analysis → `FullScreenImageViewer` | **move** to `lib/components/full_screen_image_viewer.dart` (C29) |
| comparison_results → `_SectionTitle` ⧉ | replace with `SectionHeader` |
| comparison_results → `_SegmentedWoundsSection`, `_WoundDisplayItem` | replace with 2 × `WoundImageFrame` |
| comparison_results → `_TissueClassificationSection`, `_TissueDisplayItem` | replace with `WoundImageFrame` + `TissueLegend` |
| comparison_results → `_OverlayViewSection` | replace with a section: `WoundImageFrame(image:)` + `LegendItem`s |
| comparison_results → `_OverlayFullScreenViewer` ⧉ | replace with `FullScreenImageViewer(image:)` |
| comparison_results → `_LegendItem` ⧉ | replace with `LegendItem` |
| comparison_results → `_OverlayPainter` | **keep** (draws the composited image). Compositing moves out, §6. |
| comparison_history → `_ComparisonCard` | replace with `ListRow` + `AreaDeltaChip(percent)` |
| past_records → `_WoundImagesTab`, `_TissueSegmentationTab` | delete when My Wounds / Progress replace this screen |
| past_records → `_WoundRecordCard` ⧉, `_TissueRecordCard` ⧉ | replace with `CheckListRow` |
| appointment → `widgets/appointment_card.dart` `AppointmentCard` | replace with shared `AppointmentCard`. Launching url/phone moves to screen callbacks. |
| profile → `_ChangePasswordDialog` | **keep** as screen widget, rebuilt on `AppDialog` + `AppTextField` |
| profile → `ClinicAutocompleteTextField` | **keep** as screen widget, restyled. HTTP moves out, §6. |
| upload_main → `_TipsCard` | replace with screen widget `CaptureTipsList` |
| capture → `_ShutterButton` | **keep**, restyle only |
| bounding_box → `_BoxPainter` | **keep**. Colours only may change to tokens; geometry unchanged (§7). |
| reference_object → `_ReferencePainter` | **keep**. Colours only (§7). |

---

## 6. Screen mapping

Shorthand: "uses" lists components and sections. "Move" lists logic that must leave the widget. I am only noting the moves here, not fixing anything.

### App shell — `app_shell.dart` (Stitch: Home / Wounds / Appointments / Profile chrome)
- **Uses:** `AppTopBar` (brand on Home; title on the other tabs), `AppBottomNav` (4 items), `AppAvatar`. Gradients removed. **Notification bell removed.**
- **Tabs (decided):** `AppTab { home, wounds, appointments, profile }`.
  - Upload is no longer a tab. "New wound check" pushes the upload flow as a route.
  - On success it lands on the wound detail container for that site, on the Latest tab.
- **Move:**
  - `switchTab(int)` with magic indices: Home → `switchTab(2)` (Upload), UploadMain → `switchTab(3)` (Analysis), avatar → `switchTab(5)` (Profile). Replace with `switchTab(AppTab)` (see Batch IA).
  - `_titleForIndex` / `_gradientForIndex` switch statements.
  - `ProfileBloc` creation inside `build()`.
- **R1 rebuild (after Batches IA, 4, 5; decisions AE, AH):** `AppTopBar.brand` (fixed, on both Home variants; no "Wound Care AI" subtitle) on Home; `AppTopBar.title` on Wounds / Appointments / Profile (`headlineSm`, no logo); `AppAvatar` (photo or initials from `ProfileBloc`, label "View profile") in actions → Profile, **not on the Profile tab itself**; bell removed on every tab; flat canvas. Gradient Stacks also removed from Book appointment and Appointment details (restyle only; their rebuilds stay in Batch 8), so `app_gradients.dart` is deleted in R1. Home content gets a 16px (`AppSpacing.md`) top gap under the bar. Wounds' "+ New wound" bar action belongs to R3.

### Auth
**Plan approved (review 12, decision AD); updated 15 Nov 2026 for email confirmation (on) and the `fix/rls` merge.** Stitch screens: Sign in — Mobile, Create Account, Reset Password (the forgot-password sheet). Reset password (set new password) is not in Stitch: theme only. BLoCs (`SignInBloc`, `SignUpBloc`, `ResetPasswordBloc`, `AuthenticationBloc`) are unchanged.

**Stitch differences (approved):**
1. No app bar on Sign in or Create account (root screens, switched with `pushReplacement`).
2. Sign in: `BrandMark.stacked(tagline: 'Wound Care Monitoring')`, then an `AppCard` (padding `lg`) with a `headlineMd` title and `bodyMd` / `textSecondary` subtitle.
3. The sign-in error shows under the **password field only**.
4. "New here? Create account" sits inside the card, under the button.
5. Create account: title and subtitle above the card, no `BrandMark`; the card holds fields, button and the "Sign in" link.
6. `PasswordRuleChecklist` sits under Password in `surfaceSubtle`: unmet = `radio_button_unchecked` + `textSecondary`, met = `check_circle` + `success`; semantics "<rule>, met / not met" (fixes §4a-8).
7. Every password field owns its toggle (`AppTextField.password`), including Confirm password.
8. "Create account" button has a trailing `arrow_forward`.
9. Reset sheet: `AppTextField` label "Email". The sheet stays open with Send loading until the result: success closes it and shows a SnackBar; failure shows an error under the field.

**Components per screen:**
| Screen | Shared components | Screen widgets (`lib/screens/auth/widgets/`) |
|---|---|---|
| Sign in | `BrandMark.stacked`, `AppCard`, `AppTextField` ×2 (password with `labelTrailing` "Forgot password?" as compact `AppButton.text`), `AppButton` primary (`isLoading`), `AppButton.text` (Create account), **`InfoBanner(success)`** after sign-up | — |
| Forgot-password sheet | `showAppSheet`, `AppSheet`, `AppTextField`, `AppButton` primary + text | **`ForgotPasswordSheet`** (stateful; owns and disposes its controller) |
| Create account | `AppCard`, `AppTextField` ×4, `AppButton` primary + text, `InfoBanner(danger)` for failure, `showAppDialog` + `AppDialog` (Terms) | **`PasswordRuleChecklist`** |
| Reset password (theme only) | `AppTopBar.title('New password')`, `AppTextField` ×2, `AppButton` primary (`isLoading`) | — |

**Copy (approved).** Rule: copy never promises the account is new ("Account created", "Welcome"): with email confirmation on, signing up with an existing email looks the same as a new sign-up.

| Screen | Where | Copy |
|---|---|---|
| Sign in | Brand | "VerdaSense" / "Wound Care Monitoring" |
| | Title / subtitle | "Sign in" / "Track your wound healing." (Stitch's "…with your clinic" dropped) |
| | Labels / hints | "Email" / "name@example.com"; "Password" / "Enter your password"; label link "Forgot password?" |
| | Button / link | "Sign in"; "New here?" + "Create account" |
| | Privacy line | **dropped** (Stitch "Your health data is private and encrypted."). RLS is now live (`fix/rls`); a privacy line can be reconsidered after the two-account test passes. |
| | After sign-up | `InfoBanner(success)` above the card: "Check your email (and spam folder) to confirm your account, then sign in." |
| | Validators | "Enter your email" / "Enter an email like name@example.com" / "Enter your password" |
| | Failure (`SignInFailure`, password field) | "Couldn't sign in. Check your email and password, and confirm your email if your account is new." |
| | Reset sent (SnackBar) | "If an account uses that email, we've sent a reset link." |
| Sheet | Title / subtitle | "Reset password" / "We'll email you a reset link." |
| | Field | "Email" / "name@example.com"; helper "Make sure you can open this inbox." |
| | Buttons | "Send reset link" / "Cancel" |
| | Errors | "Enter your email" / "Enter an email like name@example.com" / failure: "Couldn't send the link. Check the email and your connection, then try again." |
| Create account | Title / subtitle | "Create account" / "Create an account to track your wound healing." |
| | Fields | "Full name" / "Your full name"; "Email" / "name@example.com"; "Password" / "Create a password"; "Confirm password" / "Re-enter your password" |
| | Checklist | "8+ characters" / "Upper and lowercase" / "A number and symbol" (existing regexes) |
| | Button / link | "Create account" →; "Already have an account? Sign in" |
| | Validators | "Enter your name", "Use 30 characters or fewer", "Create a password", "Your password doesn't meet all the rules", "Re-enter your password", "Passwords don't match" |
| | Success | return to Sign in (`pushReplacement`) with `showConfirmEmailBanner: true` and `initialEmail`, which shows the success banner and pre-fills the email. The app does **not** enter AppShell (no session until the email is confirmed). |
| | Failure (`SignUpFailure`) | `InfoBanner(danger)` above the button: "Couldn't create your account. Check your connection and try again." |
| Terms dialog | Title / lead | "Terms & Medical Disclaimer" / "Read and accept these terms to continue." |
| | Bullets | "VerdaSense supports your care. It does not diagnose wounds." / "A healthcare professional must check your results." / "The AI can outline a wound or its tissue incorrectly." / "Your photos and results may be used to retrain the AI and improve its accuracy." |
| | Checkbox / buttons | "I accept the Terms of Use and Medical Disclaimer" / "Accept and create account", "Cancel" |
| Reset password | Bar / intro | "New password" / "Set a new password for your account." |
| | Fields / button | "New password", "Confirm new password" / "Update password" |
| | Success / failure (SnackBar) | "Password updated. Sign in with your new password." / "Couldn't update your password. The link may have expired. Request a new one from Sign in." |

**Autofill:**
- `AutofillGroup(onDisposeAction: AutofillContextAction.cancel)` on each screen (the default `commit` would save typed credentials when switching Sign in ↔ Create account).
- Hints: Sign in email `[email, username]`, password `[password]`; Create account name `[name]`, email `[email, username]`, passwords `[newPassword]`; Reset password `[newPassword]`; sheet `[email]`.
- `TextInput.finishAutofillContext()` only on `SignInSuccess`, `SignUpSuccess` and `ResetPasswordSuccess`, before navigation.
- iOS only offers to save with an Associated Domains `webcredentials:` entitlement (backlog).

**BLoC errors → UI (fixed copy; raw exception text never shown):** `SignInFailure` → password `errorText`, cleared on edit. `PasswordResetFailure` → sheet `errorText`. `PasswordResetSent` → close sheet + SnackBar. `SignUpFailure` → danger banner. `ResetPasswordFailure` → SnackBar. Loading: the screen tracks its own sign-in request and the sheet its own send, because `PasswordResetRequired` also emits `SignInProcess`.

**Moves:** `ForgotPasswordSheet` owns its controller (no controller created in a builder); `dispose()` for every screen controller; obscure-toggle state removed; `passwordRules(String)` pure function in the auth folder, unit-tested, used by the checklist and the validator.

**Behaviour decisions (approved):** Sign-in validator checks only "not empty" (no sign-up strength rules); the sheet adds the email format check; Reset password uses `Navigator.maybePop` on success (it can be the root route).

**Sign-in after sign-up (approved 15 Nov 2026):**
- `SignInScreen({bool showConfirmEmailBanner = false, String? initialEmail})`. Only the sign-up success path passes them; every other route keeps the defaults.
- `showConfirmEmailBanner` shows the `InfoBanner(success)` above the card; it stays until the user signs in or leaves the screen.
- `initialEmail` pre-fills the email field with the address just used to sign up.
- The banner text is announced to screen readers when the screen opens.
- Replaces the merged "Check your email…" SnackBar; navigation is unchanged (`pushReplacement` with a fresh `SignInBloc`).

**Build notes (approved 15 Nov 2026):**
- One email check for all three forms (`isValidEmail` in `lib/screens/auth/auth_validation.dart`, Sign in's pattern). Create account's old pattern had an unescaped dot and accepted addresses like `a@bcom`.
- Create account builds a new `MyUser` for sign-up instead of writing into the shared `MyUser.empty`.
- Reset password's column scrolls (keyboard / large text); its 20 / 30 gaps are now `lg` / `xl`.

**Already on `redesign` from `fix/rls` (merged 15 Nov 2026):** `setUserData` skips its upsert when there's no session (the `on_auth_user_created` trigger creates the profile row); `SignUpSuccess` shows a SnackBar "Check your email…" and replaces the screen with Sign in. The rebuild replaces that SnackBar with the Sign-in banner (above).

**Deleted afterwards:** `lib/components/my_text_field.dart` (+ export); auth-screen Cupertino imports, `_buildPasswordRequirement`, unused booleans, inline button styling. Kept: `MyAppBar`, `MainBottomNav`, `ConfirmButton`, `ActionCard` (used elsewhere).

**Simulator test steps** (iPhone SE 3rd gen, then iPhone 15 Pro; repeat key steps at the largest Larger Text size):
1. Sign in with a real, confirmed account: lands in the app.
2. Wrong password: error under Password only; fields stay filled; error clears on typing.
3. No connection (Mac Wi-Fi off or Network Link Conditioner "100% Loss"): same message; button stops loading.
4. Validation: empty fields; "abc" as the email.
5. Forgot password: sheet opens prefilled; field stays above the keyboard on the SE; empty / "abc" errors; real address: button loads, sheet closes, SnackBar; Wi-Fi off: error under the field, sheet stays open; Cancel, swipe down and tap outside close it.
6. Reset link: open the email on the Mac, `xcrun simctl openurl booted "<link>"`; "New password" opens; weak and mismatched passwords; valid one: SnackBar, then Sign in (not a blank screen); sign in with the new password; a used link shows the expired-link message.
7. Create account: rules switch unmet → met while typing; confirm mismatch; Terms dialog scrolls and its primary stays disabled until ticked; Cancel sends nothing; Accept: **returns to Sign in with "Check your email (and spam folder) to confirm your account, then sign in.", the email pre-filled, and does not enter the app.** With VoiceOver on, the banner is read out when Sign in opens. Sign in before confirming: the sign-in failure mentioning confirmation. Open the confirmation email, `xcrun simctl openurl booted "<link>"`: either the app opens signed in or a browser page opens and you sign in manually (note which). After the first sign-in, Profile shows the full name from sign-up (written by the trigger).
8. Sign-up failures: the same email again shows the same "Check your email…" banner (no new account is sent); Wi-Fi off shows the danger banner.
9. Autofill: QuickType suggests a saved password; "Save password?" needs Associated Domains and may not appear.
10. Switching Create account ↔ Sign in with typed text: no save-password prompt.
11. VoiceOver: field names, "Show password" / "Hide password", checklist "met / not met", errors announced.

### Home — `home_screen.dart` (Stitch 5 and 6, redesign)
- **Uses:**
  - returning patient: `GreetingCard`, `SectionHeader` ("Monitored wounds" + count), `WoundSummaryCard` carousel, `AppButton(primary)` "New wound check", `AppointmentCard.highlight` (or its empty state)
  - new patient: `GreetingCard`, `StateView.empty` with "Take first photo", appointment empty card (`AppCard` + `IconTile` + `AppButton.compact` "Book one")
- **Not on Home (decided):** recent comparisons, "Message team", notification bell, "Healthy healing" / "Stable closure" text.
- **Move:**
  - `StreamBuilder(getComparisons())` inside `build()` is **deleted with the comparisons section** (decided). `ComparisonBloc` is no longer provided on Home.
  - `_RecordsPreview` groups `WoundImageModel` by `woundType` inside `build()`. Move to `HomeBloc` / `HomeState`.
  - Latest area, delta, sparkline series and `AreaTrend` per wound site are computed in the BLoC.
  - Next appointment for Home needs `AppointmentBloc` / `AppointmentRepository` access on Home (Batch IA).
  - Comparison A/B selection UI moves to Compare.
- **R2 rebuild (after Batches IA, 4, 5; Home completes in Batch 6; decision AE):**
  - Returning: `GreetingCard` ("Good morning / Good afternoon / Good evening, <name>" from the device clock; no name → greeting only; "Last check: <date>"), `SectionHeader` "Monitored wounds" + "<n> wounds", `WoundSummaryCard` carousel (cards 86% wide, peek): `IconTile` (`healing`, primary, every site), site name, `WoundThumbnail.lg`, latest area (`metricDisplay` text until `MetricValue` in Batch 6), `AreaDeltaChip`, "View wound details" → `WoundDetailScreen`. Under the carousel: `InfoBanner(caption)` "Measured by AI. Ask your clinic if you're unsure." Then `AppButton(primary)` "New wound check" and the appointment section.
  - Not shown: Stitch's wound subtitle ("Post-surgical incision"; no data), per-site icons / colours, "active" in the count, sparkline (Batch 6), "Stable closure" (dropped, §4e).
  - New patient: `GreetingCard` "Welcome, <name>" + "You haven't recorded any wounds yet. Start your first wound check to begin tracking it." (decision AI); `StateView.empty` in an `AppCard` ("Start tracking your wound", "Take first photo"); the appointment section.
  - **8c (decision AQ):** `next_appointment_section.dart` now shows `AppointmentCard.highlight` (or the empty card, whose "Book one" opens the Book screen). The interim notes below are history.
  - **Interim appointment section until Batch 8:** `lib/screens/home/widgets/next_appointment_section.dart`, from `HomeBloc.nextAppointment`. With one: `AppCard`, `IconTile(event)`, "Next appointment", `StatusChip` "Booked" (check icon), date · time (formatters), clinic name from the profile (line hidden when none), `AppButton.compact` secondary "View" → Appointments tab. Without: "No upcoming appointments", "Book a check with your clinic.", `AppButton.compact` "Book one" → Book appointment. No "In-clinic wound review", room, "Message team" or "Call clinic". Replaced by `AppointmentCard.highlight` in Batch 8, then deleted.
  - **R2 build details (decision AI):** greeting and avatar names both from `ProfileState.name`; greeting by `greetingFor(now)` (05:00–11:59 morning, 12:00–17:59 afternoon, else evening); "Last check" = `HomeState.lastCheckAt`, no stray bullet; the whole `WoundSummaryCard` is one tap target (the "View wound details →" row stays as a cue); one wound → full-width card, more → 86% with peek and snapping; delta hidden without a comparable earlier check; thumbnails use `woundImageCacheKey` (`<userId>/<originalImageName>`); `kDefaultWoundSite` is shown as **"Unnamed wound"** (display only, `woundSiteLabel`); new-patient empty card: "Start tracking your wound" / "Take a photo and VerdaSense will measure the wound and track how it changes over time." / "Take first photo"; loading and error `StateView`s ("Couldn't load your wounds", "Check your connection and try again.", "Try again" → refresh). Interim appointment card: "Book one" **switches to the Appointments tab** (option A), since a second `AppointmentBloc` would leave that tab's list stale.

### My Wounds — `past_records_screen.dart` (Stitch 7, redesign; new tab)
- **Uses:** `AppTopBar.title` ("Wounds", with a "New wound" top-bar action), `SectionHeader` ("Your wounds (n)"), `WoundSiteListCard`, `StateView` (empty / loading / error, not in Stitch). One flat list; no Active / Healed split (wound status dropped).
- **Move:**
  - Grouping by `woundType` (same as Home) goes into a BLoC. Shares a helper with Home; see Batch IA.
  - `DateFormat('dd/MM/yyyy')` with the "asiaTime" offset conversion happens in the widget. Replace with the shared formatter on local time.
- **R3 rebuild (after Batches IA, 4, 5; decision AE):** `AppTopBar.title('Wounds')` + compact tonal "New wound" → `openUploadFlow`; `SectionHeader` "Your wounds (n)"; `WoundSiteListCard` rows → `WoundDetailScreen`; `StateView` loading / empty ("No wounds yet" + "New wound check") / error. Until `WoundImageFrame` (Batch 7) the card is a row (`WoundThumbnail.lg`, site, "Latest check: <date>", latest area, chevron); the 16:10 photo arrives with Batch 7. Old per-check lists and "Wound Images / Tissue Segmentation" tabs are deleted (the wound detail tabs replace them).
- **R3 build details (decision AJ):** files moved first to `lib/screens/wounds/` (`views/past_records_screen.dart`, `blocs/past_records_*`, `b22616e`); card `lib/screens/wounds/widgets/wound_site_list_card.dart` (`AppCard` + `ListRow`: `WoundThumbnail.lg` with `woundImageCacheKey`, `woundSiteLabel` title, "Latest check: <date>" via `formatDate` (created_at is `timestamptz`, parsed as UTC, shown in local time like Home), latest area via `formatArea` as the row value, no "approx."); overline "Your wounds (n)" without icon; "New wound" compact tonal action → `openUploadFlow` with no site preselected. Shell owns `PastRecordsBloc`, refreshes it on switching to Wounds, and is the **only** `RouteAware` listener (refreshes the active tab's BLoC on return; Home's own listener removed). Reload keeps the list (loading view only on the first load); pull to refresh waits for the next loaded / failed state (15 s timeout) on Home and Wounds; a failed refresh with a list showing keeps the list and shows a SnackBar "Couldn't refresh. Showing your last loaded wounds." on both tabs. `PastRecordsBloc`: stream errors via `_PastRecordsFailed`; per-check `getTissueUrl` lookups and `tissueUrls` removed. Old per-check photo / tissue lists deleted; browsing older check photos returns with Batch 6 (release checklist).

### Wound detail container — **new** `wound_detail_screen.dart`
- **Uses:** `AppTopBar.detail` (site name), `SegmentedControl.tabs` (Latest / Progress / Compare).
- **Move:** `AnalysisBloc` and `DashboardBloc` are global (they load "latest wound" and "all wounds" for the user). They need a per-wound-site filter keyed by `woundType`. This is BLoC-level work (Batch IA), not a widget change.

### Latest — `analysis_results_screen.dart` (Stitch 8 and 9, redesign)
- **Uses:** `SegmentedControl.pill` (Outline / Tissue map), `WoundImageFrame`, `TissueCompositionBar(full)` (all 3 data states), `MetricValue` + `AreaDeltaChip`, `DressingGuidanceCard` (3 states), `DoctorNoteCard(scope: check)`, `InfoBanner` ("Measured by AI. Ask your clinic if you're unsure."), `FullScreenImageViewer`, `StateView.fullPage(error)` for the failure state.
- **Move:**
  - The BLoC maps `TissueComposition?` (`state.latestTissueComposition`, already added in the uncommitted diff) into `TissueBarData`.
  - Area and delta are computed in the BLoC.
  - The Progress-history part of this screen moves to the Progress tab.
- **Data still needed (no code yet):**
  - **Dressing guidance has no data source.** It needs a field on the wound record, e.g. `dressing_suggestion` from the Space or a rules table, plus the review fields. Until then the screen passes `suggestion: null` → `noGuidance`. Adding the field touches the wound repository interface, so ask first.
  - **Doctor note / review fields** (`review_status`, `reviewer_name`, `note`, `noted_at`) don't exist yet. They are optional; the screen passes `awaitingReview` / null.

### Progress — `dashboard_screen.dart` (Stitch 10 and 11, redesign)
- **Uses:**
  - `SegmentedControl.pill` (Wound size / Tissue)
  - `AreaTrendCard` (`AreaTrendBadge`, 4 states; heading "Wound size trend", decision AF)
  - `DoctorNoteCard(scope: wound)`: the most recent note for this wound
  - `AppCard` + `SectionHeader` + `AreaDeltaChip(percent)` + `WoundSizeChart(full)` (0 / 1 / many states)
  - Tissue toggle: KPI strip (3 × `StatTile`) + `TissueCompositionBar.compact` list of the **5 most recent checks** + `SectionHeader` action "Show all" / "Show less", which **expands in place** (decided; screen-level UI state, no navigation) + `TissueLegend`
  - `SectionHeader("Progress history", actionLabel: "View all", onAction)` + a `CheckListRow` list of the **5 most recent checks** (decided; matches the Tissue view's latest 5 + "Show all"). The count is one constant shared by both views, e.g. `kRecentChecksCount = 5`. "View all" pushes `wound_history_screen.dart` with the current wound site. It replaces today's full-width "View All Records" `ElevatedButton`.
- **Move:**
  - `_calculateArea` (bbox area ÷ ppc²) is duplicated in `_WoundAreaChart` and `WoundHistoryScreen`. Both use the extracted `lib/measurement/` helper (Batch T), called from `DashboardBloc`. Also compute per-check deltas, overall %, and calibrated/uncalibrated state there.
  - `_areaSubtitle` calibration check moves to the BLoC.
  - `filteredTissueCompositions` (uncommitted) needs mapping to plain values.
  - Area trend derivation: `DashboardBloc` calls the pure-Dart rule in `lib/measurement/area_trend_rules.dart`. The rule returns its own enum `MeasuredAreaTrend { decreasing, noClearChange, increasing, notEnoughData }`, which the BLoC maps to the component enum `AreaTrend`.
- **Area trend rule (decided, thresholds open).** Hand-drawn boxes make check-to-check changes noisy, so the rule **never compares only the last two checks**.
  - Only **calibrated** checks are used (`pixelsPerCm != null`).
  - Fewer than 2 calibrated checks, or a span shorter than `kAreaTrendMinSpan` → `notEnoughData`.
  - **Primary comparison:** latest calibrated check vs the calibrated check closest to `kHealingLookback` before it (target 2–4 weeks; pick the one nearest 3 weeks inside the 14–28 day window).
  - **Fallback:** if no check falls in that window, use the trend across the last 3 calibrated checks. It counts only if the direction holds across both steps; otherwise the result is `noClearChange`, or `notEnoughData` if there are fewer than 3.
  - % change ≤ `−kAreaTrendDecreaseThreshold` → `decreasing`; ≥ `+kAreaTrendIncreaseThreshold` → `increasing`; otherwise `noClearChange`.
  - All constants live in **one place**: `lib/measurement/area_trend_rules.dart` (decided; pure Dart, no Flutter imports): `kAreaTrendLookbackMin = 14 days`, `kAreaTrendLookbackMax = 28 days`, `kAreaTrendMinSpan = 14 days`, `kAreaTrendDecreaseThreshold = 10%`, `kAreaTrendIncreaseThreshold = 10%`. These are **provisional** values (decided) and must carry a code comment saying so, to be tuned against real data.
  - Unit-tested alongside the measurement tests.
  - "Next photo due" is **dropped**.

### Wound history — `wound_history_screen.dart` (not in Stitch; theme-only, **kept**)
- **Status (decided):** stays as a theme-only screen.
  - Layout unchanged; it gets the theme and shared components only.
  - When this page is designed in Stitch, it is replaced in place in the same file.
- **Entry point:** wound detail → Progress → `SectionHeader` "Progress history" → "View all" (`onAction`). It is pushed with the current **wound site** (`woundType`).
- **Uses (if the layout stays the same):**
  - `AppTopBar.detail` (title "<wound site>", e.g. "Left leg"; the "– Records" suffix becomes subtitle "All checks")
  - `CheckListRow` in place of `_WoundHistoryCard`
  - `StatTile` in place of `_StatChip`
  - `StateView(empty)` in place of the grey "No records found" `Center`
  - `FullScreenImageViewer` from components
- **Move:**
  - Today the screen gets `wounds` (a `List<WoundImageModel>`) from `dashboard_screen.dart`, which builds the list in the widget (`state.filteredWounds.reversed`).
  - New: the screen gets **only the wound site**. It reads that site's checks from `DashboardBloc`, which filters by site and orders newest-first (Batch IA, item 4b). No filtering or sorting in the widget.
  - `_calculateArea` is replaced with the `lib/measurement/` helper (Batch T), computed in the BLoC. Area, delta and calibration state then match Progress exactly.
  - Date formatting uses `formatters.dart`.

### Compare — `comparison_history_screen.dart` (Stitch 12, redesign)
- **Uses:** `RecordSlotCard` ×2, `AppButton(primary, disabled until both picked)`, `InfoBanner` helper, `SectionHeader` "Past comparisons", `ListRow` (overlapping `WoundThumbnail`s) + `AreaDeltaChip(percent)`, `AppSheet` picker, `StateView`.
- **Move:**
  - `StreamBuilder(getComparisons())` in `build()` moves to `ComparisonBloc`.
  - `_showWoundSelectionDialog` filtering (`excludeWound`) moves into the BLoC state ("available for slot B").

### Comparison result — `comparison_results_screen.dart` (Stitch 13, redesign)
- **Uses:**
  - `AppTopBar.detail` ("16 Sep vs 14 Oct 2026")
  - `WoundImageFrame` ×2 with corner labels
  - delta section (`MetricValue` A → B + `AreaDeltaChip` cm² and %)
  - tissue section (`WoundImageFrame` ×2 + `TissueLegend`)
  - overlay section (`WoundImageFrame(image:)` + `LegendItem` ×2)
  - `InfoBanner`
  - `FullScreenImageViewer`
- **Move:** `_createOverlayImage` / `_resizeImage` run in `State`. They `http.get` both mask URLs, decode codecs, composite RGBA pixels and resize with `PictureRecorder`. Move to `ComparisonBloc` (or a helper the BLoC calls); the screen receives the finished image bytes and a loading / error state.

### Appointments — `appointment_main_screen.dart` (Stitch 18 and 19, redesign)
- **Built in 8c (decision AQ).** Stitch fetched fresh 17 Nov 2026 (Appointments, Appointments — Past). Differences kept on purpose: top-bar Book (no FAB), banner on both tabs, "Past" instead of "Completed", Join call / Call clinic added. `appointment_details_screen.dart` and the old `widgets/appointment_card.dart` are deleted.
- **8e (decision AR):** upcoming cards add **Reschedule** (`edit_calendar`) before Cancel; hidden once the appointment has started or when it has no calendar event (reschedule-slot refuses both). Not on Home.
- **Uses:** `AppTopBar.title` with a **top-bar "Book" action** (`AppButton.compact`; decided, no FAB), `SegmentedControl.tabs` (Upcoming / Past), `InfoBanner(warning)` Emergency, `AppointmentCard.list` + action row, `StateView.empty` ("No past appointments", "No upcoming appointments").
- **Move:** `url_launcher` maps / phone calls happen inside `AppointmentCard`. Move them to screen callbacks (still UI-layer). The cancel confirm dialog becomes `AppDialog.destructive`.
- **Cancel appointment copy (approved, review 12):** used by both `appointment_card.dart` and `appointment_details_screen.dart`.

  | Part | Copy |
  |---|---|
  | Title | "Cancel appointment?" |
  | Message | "This can't be undone." |
  | Confirm (`AppButton.destructive`, on top) | "Cancel appointment" |
  | Dismiss (`AppButton.text`) | "Keep appointment" |

### Book appointment — `book_appointment_screen.dart` (Stitch 20 and 21, redesign)
- **Built in 8d + 8e (decision AR).** Stitch fetched fresh 17 Nov 2026 ("Book appointment", "Appointment Booked — Centered"; no Reschedule screen in Stitch, so Reschedule reuses this one).
- **Uses:** `AppTopBar.detail`, `AppCard` + `SectionHeader.overline` / `title` step headings, `SelectChip` (type), `CalendarMonthGrid`, `TimeSlotGrid`, `InfoBanner(warning)` (profile missing name/phone), `AppButton(primary)` "Confirm booking" / "Confirm new time", `AppDialog.success` (Booked / Rescheduled) with a summary (`AppCard.subtle`, `IconTile.sm` rows), `AppButton(secondary)` "Add to calendar", `AppButton(primary)` "Done".
- **State:** a screen-scoped `BookingCubit` (type, day, free times, chosen time, submit); the shared `AppointmentBloc` only lists and cancels.
- **Differences from Stitch, kept on purpose:** a Step 1 type choice (In clinic / Video call); only free times (no struck-through taken slots); hourly slots 09:00–16:00 (Stitch shows half hours); day cells ≥48pt tall (Stitch 36px); invite line under the button; "Add to calendar" only when no invite was sent; no "Dr." toast.
- **Moved / removed:** the direct `functions.invoke('get-slots')` in widget state → `AppointmentRepository.getAvailableSlots` via the cubit; the automatic `Add2Calendar` call after every booking (it used naive clinic time) → the button only; the unused `userClinicLocation` parameter; the raw "Error: …" SnackBar.

### Profile — `profile_screen.dart` (Stitch 22, redesign)
- **Built (decision AT).** Stitch "Profile" fetched fresh 18 Nov 2026.
- **Uses:** header `AppCard` (`AppAvatar.lg` with its photo badge, name, email, `AppButton(secondary)` "Edit profile"), `InfoBanner(warning)` "Add your details" + "Add details" when name or phone is missing, `SectionHeader.overline` + `AppCard` + `ListRow`s + dividers (Personal details: Name, Phone, Date of birth, "Not added" when empty; Security: Change password), `ListRow(destructive)` Sign out + `AppDialog.destructive` confirm. Pushed **Edit profile** screen (`AppTopBar.detail`, `AppTextField`s, date picker, Save). `ChangePasswordDialog` (`profile/widgets/`, `AppDialog` + password `AppTextField`s).
- **Differences from Stitch, kept on purpose:** no bell, no avatar on Profile (decision AH); no "My clinic" group (one clinic; Appointments shows it); no Preferences ("Hide wound photos", Notifications) or "Data and privacy"; a Security group (Change password) and the missing-details banner, which Stitch doesn't have.
- **Removed:** `ClinicAutocompleteTextField` (Google Places calls in widget state) and the "Set Clinic" dialog; the dead "Preferences" row.

### Upload flow (last)
- **Prerequisites checked 18 Nov 2026 (decision AU):** portrait EXIF and pixel units are consistent end to end (photo uploaded unchanged; Flutter and Gradio 5.16 both apply EXIF orientation; reference line, boxes and `total_pixels` all use the full-resolution upright pixels of the same file). Regression guard `test/screens/upload/upload_regression_test.dart` (`0d23261`) pins stored values; it must stay green unchanged.
- **Step 1 of 4: Choose** — `upload_main_screen.dart` (Stitch 14). **Built in b1.** `StepProgressHeader(1, 4, 'Choose')`, "Which wound?" `SelectChip` → `AppSheet` (`ListRow`s + "Add a new wound" → `AppDialog` + `AppTextField`), optional (none = "Unnamed wound"), `SectionHeader.overline` "Add a photo" + `ListRow` ×2 (Take a photo / Choose from gallery, `IconTile.sm`), `CaptureTipsList` (no "scale card" claim: "a ruler or an object of known length"). Gallery errors: "Couldn't open your photos." `ActionCard` deleted (unused).
- **Capture** — theme only, **built in b1**: `MyAppBar` "Take a photo"; camera that can't start → `StateView` "Couldn't open the camera" + "Go back" (was an endless spinner); shutter ignores repeat taps; "Couldn't take the photo. Try again."
- **Step 2 of 4: Set scale** — Reference object, **built in b1**, theme only outside the image (§7). **Step shown as the `MyAppBar` subtitle "Step 2 of 4" (not a `StepProgressHeader` row, which would shrink the image area and change the regression guard's pinned values).** `AppButton` held at 54; Zoom/Draw pill, scale pill and reset in tokens; painter on `AppColors.measureLine` / `measurePoint` (same values). Length dialog → `AppDialog` + `AppTextField` (same rule).
- **Step 3 of 4: Mark** — `bounding_box_screen.dart` (Stitch 15), **built in b1** within §7: `MyAppBar` "Mark the wound" + subtitle "Step 3 of 4" (same 57px; `MyAppBar.subtitle` added, text scale ≤1.3 in the bar); `AppButton` held at 48 ("Draw a box slightly larger than the wound" / "Analyse N wound region(s)"); painter and region chip colours only. **b2:** the success/error dialogs are gone; "Analyse N wound region(s)" opens Analyse. Analyse can't be sent twice (button disabled while saving; `UploadBloc` ignores a second save). `ConfirmButton` deleted (unused).
- **Step 4 of 4: Analyse** — `analysing_screen.dart` (Stitch 16 and 17), **built in b2.** `StepProgressHeader(4, 4, 'Analyse')`, `AppCard` with the photo (`WoundImageFrame`, 160 square), "Analysing your photo", `ProcessingStepList` with two indeterminate steps ("Finding the wound outline" → "Measuring and saving your check"; no %, no model version, no "margins"/"verified"), "This can take up to a minute.", `InfoBanner.caption` `kAiMeasuredCaption`. The screen sends the work itself (Mark's boxes, or the redrawn scale), so no result arrives before it listens. Success opens the wound's Latest tab (as "See results" did).
  - **Back while analysing or saving: blocked** (`PopScope(canPop: false)`: system back, iOS swipe, Android back; no back arrow or X). Chosen over cancel because a request already sent to the Space can't be withdrawn, so cancel couldn't promise "no save". Back works again on an error.
  - **Errors** (full page, `StateView.error` + `AppButton`s). `UploadBloc.failureOf` maps exceptions to `UploadFailure`; the screen shows only its own copy (`AnalysingScreen.failureCopy`), never raw text. No connection → Try again; timed out / 503 (Space sleeping) → Try again; rejected / no result → Try again, Retake photo; no wound found → Redraw the box, Retake photo; saving failed → Try again (re-saves the held AI result, no second Space call); box outside the photo → Redraw the box, Retake photo; anything else → Try again. Every error ends with Back to home. "Redraw the box" only appears when Mark is the screen below (not after a scale redraw). Try again re-sends the same photo, file name and boxes; `UploadBloc` ignores it unless the state is an error (no double analysis).
  - **Scale check** (`lib/screens/upload/scale_check.dart`, pure, decision AU): previous = newest check of the same site from the app-wide `DashboardBloc`, passed in by `upload_flow.dart` (none without it). Runs after the AI result, before saving. `AppDialog` (standard tone: there is no warning tone; not dismissible) "Check the scale" + approved message; "Redraw reference line" → back to Set scale with the AI result held (`UploadStatus.redrawingScale`) → confirm → Analyse re-runs the check (dialog again if it still fires) → saves with the new scale, **no second Space call**; "Save anyway" saves as drawn.
  - **Stored values unchanged:** `lib/measurement/` untouched; regression guard unchanged and green.

---

## 7. Geometry-sensitive screens

> **ReferenceObjectScreen and BoundingBoxScreen: theme only outside the image area; image area geometry unchanged; rebuild last. The measurement unit tests (Batch T) come right after Batch 0.**

Measurements depend on these layouts:
- `pixelsPerCm` is computed from a line drawn in original-image pixels (`local / baseScale`).
- Boxes are reported in UI coordinates and converted using `UploadUiImageSizeUpdated(uiWidth, uiHeight)`, which is the size of the whole `Scaffold` body.

Decided: the app's geometry is kept **exactly** as below, and the reference-line colours stay high-contrast.

### 7a. Letterbox conversion check (read-only investigation, 13 Nov 2026)

**Question:** boxes are drawn over the whole Scaffold body, but the image is drawn with `BoxFit.contain` (letterboxed). Does anything account for the letterbox offset and scale?

**Finding: yes, the app does it on the client.** `UploadBloc.convertUiBoxesToOriginal` (`lib/screens/upload/blocs/upload_bloc.dart:97–123`) does three things:
- `scale = (uiWidth / imageWidth).clamp(0.0, uiHeight / imageHeight)`, which equals `min(uiW/imgW, uiH/imgH)`. That is the `BoxFit.contain` scale.
- `dx = (uiWidth − imageWidth·scale) / 2` and `dy = (uiHeight − imageHeight·scale) / 2`. That is the centred letterbox offset, matching `Image`'s default `Alignment.center`.
- `real = (ui − offset) / scale` for each edge.

This is correct **as long as** three things hold:
- `uiWidth` / `uiHeight` are exactly the `Stack` size the image is laid out in. They are today: both come from the same `LayoutBuilder` constraints, and the image is `Positioned.fill`.
- The image keeps `Alignment.center`.
- `imageWidth` / `imageHeight` come from the same decode the `Image.file` widget shows. `_onSaved` uses `decodeImageFromList` on the same file.

The backend receives boxes already in original-image pixels, converted to Pascal VOC by `_convertToPascalVoc`. Nothing in this repo suggests the backend re-applies a letterbox correction, so there's no double correction.

**Remaining risks (for the tests to pin down):**
1. **Boxes are not clamped to the displayed image.**
   - Drawing or dragging is clamped to the whole body (`constraints.maxWidth/maxHeight`), not to the image rect.
   - A box that starts in the letterbox band converts to negative or >image coordinates, which are sent to the backend as-is.
   - **Decided: clamp in the conversion.** After converting, each box is clamped to `[0, imageWidth] × [0, imageHeight]` in the extracted `lib/measurement/` conversion function used by `UploadBloc`. Boxes with no area left after clamping are dropped.
   - **If all boxes are dropped** (decided): `UploadBloc` stops before calling the repository. Nothing is uploaded and no empty request is sent. It emits the existing error state with the message **"Draw the box over the wound in the photo"**, and the user stays on the Mark screen to redraw. This uses the existing `UploadStatus.error` path; only the message is new.
   - BoundingBoxScreen's gesture maths and geometry stay unchanged.
   - This changes behaviour (edge boxes are trimmed), so Batch T tests it before and after.
2. **EXIF orientation.**
   - Flutter's decoder applies EXIF orientation, so the on-screen image and `decodeImageFromList` agree, and portrait camera photos come out with width and height swapped.
   - The **original file** is uploaded to Gradio. If the Space opens it without `ImageOps.exif_transpose`, its pixel grid is rotated relative to the boxes.
   - **Decided: EXIF check in Batch T.** One test uses a fixture JPEG with EXIF orientation 6 (rotated 90°) and asserts the conversion uses the oriented width and height. For the Space side, see risk 2b below.
   - **2b.** Space source read (§7c): the Space code does no EXIF handling and relies on Gradio's `gr.Image(type="pil")` preprocessing. Gradio is believed to apply `exif_transpose`, but I couldn't verify it locally. The end-to-end portrait-photo test settles it (§7c; tracked in `design/backlog.md`).
3. **Stale UI size.**
   - `UploadUiImageSizeUpdated` is dispatched from a post-frame callback on every build.
   - If the body size changes after the last box is drawn (keyboard, rotation, a new app-bar subtitle line), the stored size would be wrong.
   - This is why §7 forbids layout changes that alter the body size.
4. **Scaffold body includes nothing else today.** Any overlay added *inside* the Stack, such as a step header row, must be `Positioned` and must not shrink the image area. A `Column` row above the image would break the conversion.

The tests listed in §8 Batch T cover the conversion maths, including letterbox on both axes and boxes partly outside the image.

### 7b. Screen-by-screen limits

#### BoundingBoxScreen (`bounding_box_screen.dart`)

**Must not change:**
- `Scaffold` structure. `appBar` height stays at the current preferred size (`kToolbarHeight + 1`). `bottomNavigationBar` padding stays at `fromLTRB(16, 0, 16, 20)` and the button height at 48. All three set the body size that is sent as the UI image size.
- `LayoutBuilder` → `Stack` → `Positioned.fill(Image.file(fit: BoxFit.contain))` → `Positioned.fill(GestureDetector(CustomPaint))`.
- The `UploadUiImageSizeUpdated` post-frame dispatch. This is logic in `build()`; it is noted but stays until the tests exist.
- All gesture maths: clamping, minimum box size 15px, delete hit area 28px.
- `_BoxPainter` geometry: rects, delete circle radius 12, cross offsets.
- Multiple-box support (Stitch shows a single box with corner handles). **Kept (decided).**
- The 4:5 framed photo, side-by-side Retake / Analyse buttons and a separate step-header row from Stitch are **not** applied (decided). The step shows only as the app bar subtitle, at the same app bar height.

**Safe to restyle:**
- App bar: **keep `MyAppBar`** (57px, `kToolbarHeight + 1`); token colours and title text style only, same `preferredSize` (review 12; not `AppTopBar`, which is 64px).
- Bottom button visuals via `AppButton` (same 48 height, same padding). Label copy, e.g. "Analyse 1 wound region".
- Instruction copy: "Draw a box slightly larger than the wound." Only as the app bar subtitle or inside the existing button area, so no new layout row.
- `_BoxPainter` **colours only**: fill → `primary` at 20%, stroke → `primary`, delete circle → `danger`, cross → `onPrimary`.
- Region-count chip: colours and text style only, same position and size, text at least 14px.
- Success / error dialogs → `AppDialog`, or replaced by navigation to the Analysing screen.

#### ReferenceObjectScreen (`reference_object.dart`)

**Must not change:**
- `Column` → `Expanded(image area)` + bottom button container (padding `20, 16, 20, 32`, height 54).
- `LayoutBuilder` fitted-size maths, `baseScale`, `InteractiveViewer` settings (min 1, max 5, `boundaryMargin` zero, pan/scale locks), `SizedBox(fittedWidth, fittedHeight)`, `Image.file(fit: BoxFit.fill)`.
- Gesture → original-pixel conversion, `_calculatePixelsPerCm`, `_resetZoom`.
- `_ReferencePainter` geometry (dot radius 5, stroke width 3).

**Safe to restyle:**
- App bar: **keep `MyAppBar`** (57px); token colours and title text style only, same `preferredSize` (review 12; not `AppTopBar`).
- Bottom button visuals via `AppButton` (keep the 54 height, or change only together with tests).
- Zoom / Draw toggle pill → `SegmentedControl.pill` look. It is positioned over the image, so keep its position and size.
- "Scale: 1px = x mm" pill (colours, text style).
- Reset icon button (colours).
- "Enter real-world length" dialog → `AppDialog` + `AppTextField`.
- `_ReferencePainter` colours: **keep the current high-contrast red dots on a yellow line** (decided). They are deliberately not mapped to brand tokens; define them as named constants in `lib/theme/` (e.g. `AppColors.measureLine`, `AppColors.measurePoint`) with the same values.

**Prerequisite before touching either file:** the Batch T unit tests (§8). Tests already exist for pixels-per-cm, UI-to-image box conversion and area in cm².

### 7c. Area source investigation: bounding box vs mask (read-only)

**Current state:** displayed wound area is `Σ(box.width × box.height) / pixelsPerCm²` on the converted (original-pixel) boxes. That is the **bounding-box** area, which is always larger than the wound. It is computed in two widgets (`_calculateArea`).

**Question:** could `tissue_stats.total_pixels / pixelsPerCm²` replace it? Two things must hold: (1) `total_pixels` is the wound mask's pixel count, and (2) the mask is at the same resolution as the image `pixelsPerCm` was measured on.

**Source read:** the Space clone at `~/WoundSegmenter` (remote `huggingface.co/spaces/wingteng/WoundSegmenter`, commit `7d65f29`, 13 Nov 2026).
- Files read: `app.py`, `model.py`, `k_means_cluster.py`, `requirements.txt`. No env or secret files were opened.
- Note: the folder you named, `~/verdasense-space`, doesn't exist. This is the clone I found.

| Check | Finding (with source) | Status |
|---|---|---|
| Resolution `pixelsPerCm` is measured in | Original decoded pixels of the selected file (`reference_object.dart`: `decodeImageFromList`, then `local / baseScale`). No downscale on pick. | **Holds** |
| Image sent to the Space | The same original file (`_uploadToGradio`), with boxes in original pixels | **Holds** |
| Mask resolution | `model.py` `WoundSegmenter.predict` runs at 1024×1024: the input is resized with aspect ratio *not* preserved, and boxes are scaled by `1024/w`, `1024/h`. Each accepted mask is then interpolated back to **`(h_orig, w_orig)`, the size of the PIL image the Space received**, and thresholded `> 0`. The combined mask (`app.py`) and the returned mask image are at that same size. | **Holds** |
| What `total_pixels` counts | `k_means_cluster.py` `_compute_tissue_stats`: `total_pixels = count_nonzero(mask > 0)` on the **combined binary wound mask**. It includes unclassified pixels and is computed before tissue classification affects anything. | **Holds**: it is the mask's pixel count |
| Multiple boxes | `app.py`: `combined_mask = clip(sum(masks), 0, 1)`. The **union** of all boxes' masks, so overlapping boxes are counted once. | Known |
| Boxes below confidence | `predict` drops masks with score ≤ 0.80. `total_pixels` covers **only accepted boxes**, while today's box area sums **all** drawn boxes. | Known; a difference to be aware of |
| When `tissue_stats` is null | `cluster` returns `None` for an empty mask or when no pixel is classified. Older records have no `tissue_stats` (the column is new, uncommitted). | Known; fallback needed |
| Box coordinates | No clipping in the Space. Boxes are scaled straight into the SAM prompt, so out-of-image boxes reach the model as-is. An empty box list raises `gr.Error("Bounding boxes list cannot be empty.")`. | Confirms decision G and the all-dropped guard |
| EXIF orientation | `app.py` / `model.py` do **no** EXIF handling; they use whatever PIL image Gradio passes in (`gr.Image(type="pil")`, `gradio==5.16.0`). To my knowledge, Gradio's `Image` preprocess applies `ImageOps.exif_transpose`, which would match Flutter's oriented decode. Gradio isn't installed locally, so **I could not verify this**. | **Unverified** (Gradio library, not Space code) |

**Conclusion: both conditions hold.** `total_pixels` is the wound-mask pixel count, and the mask is at the input image's resolution. That is the resolution `pixelsPerCm` uses, provided Gradio's orientation matches Flutter's.

So `area = total_pixels / pixelsPerCm²` is a valid, tighter wound area for checks that have `tissue_stats`. **Approved (decision R):**
- `mask` area when `tissue_stats != null` and the check is calibrated; otherwise box area labelled "approx." (`MetricValue` `AreaMethod`).
- Deltas and `AreaTrend` compare checks **by the same method**. Within one wound, if any compared check lacks `tissue_stats`, use box area for that comparison. Mixing methods would show false shrinkage, because mask area is always smaller than box area.
- Computed in `lib/measurement/`, covered by Batch T test 5.

**EXIF check (end-to-end, one-off):** not run yet. It is tracked in `design/backlog.md` ("Portrait photo rotation (EXIF) test") and in `design/release-checklist.md`. It must be done **before the upload-flow restyle or at the first real-device test, whichever comes first**.
- If the returned overlay lines up with the drawn box, Gradio transposes and nothing changes.
- If it doesn't, the app should upload an oriented re-encode. That changes the upload flow, so ask first.
- Its result is recorded here and in the backlog entry. It doesn't block Batch 0.

## 8. Build order

**Batch 0 — Theme** (CLAUDE.md step "theme"). Not components.
- Files:
  - `lib/theme/app_colors.dart` (incl. `measureLine` / `measurePoint`), `app_typography.dart`, `app_spacing.dart`, `app_radii.dart`
  - `app_theme.dart`: light only; full `ThemeData` incl. app bar, button, input, `SnackBar`, `Switch`, `Dialog`, bottom sheet and `DatePicker` themes; flat, no shadows.
    - Hand-built `ColorScheme`: **every role Material 3 widgets fall back on is set explicitly to a palette token**, so date pickers, menus, chips and sheets get no off-palette tints. That covers:
      - primary / secondary / tertiary families
      - error family
      - surface, `onSurface`, `onSurfaceVariant`
      - `surfaceContainerLowest` / `Low` / (base) / `High` / `Highest`, `surfaceDim` / `surfaceBright`
      - outline, `outlineVariant`
      - `inverseSurface` / `onInverseSurface` / `inversePrimary`
      - shadow, scrim
      - `surfaceTint = transparent`
    - Any role left default must be commented as deliberate.
    - Theme files are generic and hold no sample data.
    - No global `toolbarHeight`, `visualDensity`, `materialTapTargetSize` or `iconButtonTheme`, and button minimum height ≤ 48 (§7).
  - `lib/components/formatters.dart` (`formatDoctorName` returns `null` when there's no name; "—" only for missing numbers)
  - Inter font assets, `OFL.txt` and the pubspec entry (download only after approval)
  - `components.dart` barrel
  - the empty `lib/dev/component_gallery_screen.dart`, plus **`lib/dev/main_gallery.dart`**, a separate entry point (`flutter run -t lib/dev/main_gallery.dart`) that opens the gallery with `AppTheme.light()`. It isn't reachable from the app, and there's no Profile button.
  - Tests: formatters (dates, times, area, U+2212 signed delta, percent, `formatDoctorName` incl. Chinese-order, Malay-style and null names); geometry guard for ReferenceObject / BoundingBox.
- Unlocks: theme-only restyling of every screen.

**Order (revised, review 9; progress 15 Nov 2026):** Batch 0 ✅ (`7f45448`) → T-a ✅ (`78e91e9`) → Batch 1 ✅ (`f6b458a`) → 2 ✅ (`1d852b0`) → 3 ✅ (`e58742b`) → Auth ✅ (`d8a86c0`) → IA ✅ (IA-1 `871518d` … IA-6 `90d9796`) → 4 ✅ (`8fe70c0`) → 5 ✅ (`d2afa62`) → R1 ✅ (`4b2b301`) → R2 ✅ (`857cdca`, cache fix `8612db2`) → R3 ✅ (`78bf1e6`) → T-a manual run ✅ → T-b ✅ (`5a9cb79`) → T-c ✅ (`8774e2a`) → **gate: T-b + T-c + T-a manual run** → Batch 6 → 7 → 8.

**Batch T — Measurement maths and tests.** Split into three commits. T-a is done, including its manual run; **T-b and T-c are deferred to just before Batch 6**.

`lib/measurement/` uses Dart plus **`dart:ui` geometry types** (`Offset`, `Size`, `Rect`) only. No `package:flutter`, BLoCs or repositories, and components never import it (decision V).

The extraction is approved with conditions (review 4):
- behaviour identical in T-a
- only call sites change in widgets
- no changes to widget trees, sizes or gestures in `reference_object.dart` / `bounding_box_screen.dart`

**T-a — Pure extraction (behaviour identical).** ✅ Committed `78e91e9`. **Manual run ✅ passed (15 Nov 2026):** phase2 vs redesign on 4 stored cm² checks (two of wound A, wound B, one with overlapping boxes): chart tooltips and Wound history identical; chart point counts, order and y-axis labels identical for A and B; a calibrated check saved in redesign (scale pill, Draw, boxes kept after zoom) shows the same area in phase2. **px² not tested by hand**: the app requires a reference before boxes can be drawn and the test account has no uncalibrated checks, so px² relies on the pinned unit tests.
- **Files:**
  - `scale.dart`: `containFit`, `baseScaleFor`, `toImagePixels`, `pixelsPerCm`
  - `box_conversion.dart`: `uiBoxesToImage`
  - `wound_area.dart`: `boxArea(Iterable<Size>, double? ppc)` → `WoundArea { value, calibrated }`
  - `measurement.dart`: barrel
- **Call sites:**
  - `reference_object.dart` (fitted size, `local / baseScale`, `_calculatePixelsPerCm`)
  - `UploadBloc.convertUiBoxesToOriginal` (stays public and delegates)
  - `dashboard_screen.dart` and `wound_history_screen.dart`: both `_calculateArea` copies are removed
- **Tests pin CURRENT behaviour:**
  - letterbox both axes, exact fit, upscale, round trip
  - **unclamped** boxes partly in the letterbox band (negative / past-the-edge coordinates)
  - overlapping boxes counted twice
  - no boxes → 0
  - scale null / 0 / negative → uncalibrated px²
  - `pixelsPerCm` with a zero-length line → 0, and with cm = 0 → infinity. This documents the raw function; the length dialog already rejects ≤ 0.
  - An old-vs-new equivalence table.
  - The geometry guard still passes.

**T-b — Behaviour changes.** Built at the pre-Batch-6 gate (decision AK). **Final shape (review 18):**
- `clampBoxesToImage(boxes, imageSize)` in `box_conversion.dart`, separate from `uiBoxesToImage` (which stays exactly as T-a verified it; its pinned tests and equivalence tables are **unchanged**, replacing the "narrowed tables" note below). Clamps each edge to `[0, W] × [0, H]` and **drops boxes under 1 image pixel** wide or tall.
- `UploadBloc._onSaved`: after decoding, convert → clamp/drop; none left → error "Draw the box over the wound in the photo" with **0 repository calls**. The check runs after the `saving` state, so a repeated bad save shows the error dialog every time. Partly outside boxes save clamped, without a message.
- **EXIF:** verified before building that `decodeImageFromList` (the save path) and `FileImage` (BoundingBox's `Image.file`) both apply the orientation tag (a 40 × 30 file tagged 6 decodes as 30 × 40 in both). The fixture is written with ImageIO (`test/fixtures/make_exif_fixture.swift`) because a hand-built EXIF block wasn't recognised by readers.
- **Old stored checks are unchanged in T-b:** boxes saved before T-b can extend outside the photo and give too-large box areas; display stays as is (the T-a match stays valid).
- **For T-c:** old checks without `tissue_stats` will keep their possibly too-large box areas even after mask area arrives. **Decide in T-c whether to clamp those at display time** (it changes values patients have already seen).
- **Length dialog:** moved into `lib/screens/upload/widgets/length_input_dialog.dart` (`LengthInputDialog`, pops the length or null) so it can be tested directly; Reference opens it the same way and applies the value exactly as before (set length → pixels/cm → reset zoom). Same title, field, buttons and `> 0` rule; new error "Enter a length greater than 0 cm" with an icon. No layout, size or gesture change in Reference.
- **Manual portrait-photo check:** the Space opens uploads with `gr.Image(type="pil")` (gradio 5.16.0), believed to apply EXIF orientation but not confirmed in its source; a portrait check's outline must line up with the wound.

- **Clamping:** converted boxes are clamped to `[0, W] × [0, H]`, and boxes left with zero area are dropped.
- **Stopping the upload:** if all boxes are dropped, `UploadBloc._onSaved` emits error "Draw the box over the wound in the photo" before calling the repository.
- **Tests:**
  - The pinned unclamped test is updated to the clamped result.
  - Dropping: a box entirely in the band; a mix of valid and invalid boxes.
  - **Bloc test** with a recording fake repository:
    1. all boxes in the band → error state with the new message, **0 repository calls**
    2. then **redraw with a valid box → save → the repository IS called**, so the bloc doesn't stay stuck in the error state
    3. a control case where one valid box saves directly
  - **EXIF:** fixture `test/fixtures/exif_orientation_6.jpg`, a 40×30 JPEG tagged orientation 6. It's made with macOS `sips` and a Python byte script (no new dependency), and the method is documented next to the file. The test asserts it decodes as 30×40 and that converted boxes fall inside.
- **Length dialog (decided, review 9):** it already rejects empty, 0 and negative input (`val > 0`), but silently.
  - T-b adds an inline error under the field, with an error icon and the text "Enter a length greater than 0 cm", so it isn't shown by colour alone.
  - It shows when OK is tapped with invalid input and clears on valid input.
  - Dialog only; no layout change in `reference_object.dart`.
- **Equivalence tests:** the T-a box-conversion equivalence tables are **narrowed to boxes fully inside the image** (where clamping changes nothing), not deleted. The tests that pinned unclamped behaviour are updated to expect clamping or dropping.

**T-c — Healing rules and mask area.** Built at the pre-Batch-6 gate (decision AL). **Final shape (review 19):**
- `lib/measurement/area_trend_rules.dart`: `MeasuredAreaTrend`, `AreaPoint`, `measuredAreaTrend()`, provisional constants (+ new `kAreaTrendTarget` 21 days). Calibrated, dated checks only; **then only the latest run** (the newest consecutive checks measured the same way as the latest one; **changed by decision AN** after the simulator review: the earlier "box for all" comparison across a method change made the badge contradict the mask-based chip); < 2 or a span under 14 days → notEnoughData; main: latest vs the check 14–28 days before nearest 21 (tie → older); fallback: last 3 checks, which must **span ≥ 14 days** (else notEnoughData) and change the same direction across both steps (else noClearChange), **percentage from the first of the three to the last**; ±10%; same method follows from the run (all mask or all box; the old "else box for all" is gone); baseline 0 → notEnoughData.
- `wound_area.dart`: `AreaSource { mask, box }` on `WoundArea` (`approximate` = box), `maskArea(total_pixels, ppc)` = `total_pixels / ppc²`, `checkWoundArea()` (mask when tissue data and a scale exist, else box). `tissue_composition` is the column; `tissue_stats` is the Space's name for it.
- **Change chip (updated in 6b, decision AM):** shown only when the last comparable check used the same method, else hidden (no box − box fallback).
- **Every check shows its own value everywhere** (mask, or box shown "approx."): Home card, Wounds row, Wound history, Progress chart tooltip. **The chart breaks the line where the method changes** (one line per run, `sameSourceRuns`) instead of joining box to mask; the full version goes in `WoundSizeChart` (Batch 6). **The change chip and the trend keep the same-method rule** (mask − mask, else box − box shown "approx."; never mask − box).
- `formatArea(approximate:)` → "approx. 18.4 cm²", `spokenArea()` → "approximately …"; `AreaDeltaChip.approximate`; `ListRow.valueSemanticsLabel`.
- Trend provided (`WoundSiteSummary.trend`, `DashboardState.areaTrendForSite`); **shown from Batch 6**.
- No database changes and no backfill in T-c. Old checks without tissue data keep their box areas, **not clamped at display time (§3: option A, decided)**.
- **DB-0 (read-only, 15 Nov 2026):** 93 checks, **93 with a scale**, **7 with `tissue_composition`** (all 7 can use mask area), **0 with boxes off the left or top** (this count can't see right/bottom overflow: no image size is stored). Columns confirmed: `id` uuid, `user_id` uuid, `image_url`, `bounding_boxes` jsonb, `created_at` timestamptz, `"pixelsPerCm"` double, `wound_type`, `tissue_composition` jsonb. **Unused by the app** (no code reads or writes them; left unchanged): `granulation_pct`, `slough_pct`, `necrotic_pct`, `wound_area_cm2`, `wound_area_px`, `ime_results`.
**T-c — Healing rules and mask area.** Later, **just before Batch 6** (decided):
- `area_trend_rules.dart` (`MeasuredAreaTrend`, provisional constants)
- mask area `total_pixels / ppc²` with the same-method rule
- their tests

- Unlocks: T-a and T-b unlock the Reference / BoundingBox restyle (within §7). T-c unlocks the screens that show the area trend or mask area.

**Batch 1 — Foundations:** `AppButton`, `AppCard`, `SectionHeader`, `IconTile`.
- Unlocks: nothing complete yet; base for everything.

**Batch 2 — Forms and feedback:** `AppTextField` (owns the obscure toggle), `StateView`, `InfoBanner`, `BrandMark`.
- Unlocks: **Sign in**, **Create account**, **Reset password** (theme-only).

**Batch 3 — Overlays and chrome:** `AppSheet`, `AppDialog`, `AppTopBar`, `AppBottomNav`.
- Unlocks: the Auth forgot-password sheet and Terms dialog. Also the chrome for **App shell**, but the shell itself waits for Batch IA.

**Batch IA — Navigation and BLoC work for the Stitch IA** (not components; plan approved 15 Nov 2026, decision AE). It must land before the App shell, Home and My Wounds rebuilds. BLoC events and states listed are additions; existing ones keep their behaviour. **No repository interface changes:** per-site filtering happens in the BLoCs on the `getWounds()` stream; comparisons are matched to a site through their two image names (`WoundComparisonModel` has no `woundType`); Home's next appointment uses the existing `getAppointments()`. One commit per step; the app runs after each.

1. **IA-1 · Wound-site grouping helper.** `lib/screens/home/wound_sites.dart` (pure Dart; used by Home and the Wounds tab, both in `lib/screens/home/`; **not** in `lib/measurement/`, which stays pure maths). `List<WoundImageModel>` → `List<WoundSiteSummary>`, one per `woundType` (null → `'Default Wound'`, as today): checks newest first, latest check, latest area + calibrated flag (via `boxArea`), delta vs the previous check measured the same way (null when none), area series for the sparkline, check count. Sites sorted by latest check. No `AreaTrend` (T-c). Replaces the grouping in `_RecordsPreview` and `past_records_screen.dart`. Unit-tested.
2. **IA-2 · Per-site selection.** `AnalysisBloc`: `AnalysisSiteSelected(String? woundType)`; latest / recent become that site's; `null` = today's all-sites behaviour. `DashboardBloc` already filters (`DashboardWoundTypeSelected`); IA adds `recentChecks` (newest `kRecentChecksCount` = 5). `WoundHistoryScreen(woundSite: …)` reads the site's checks newest first from `DashboardBloc` (`BlocProvider.value`); the `filteredWounds.reversed` ordering moves into the BLoC. **Per-check area / delta / calibration / overall % / `AreaTrend` move to the Progress rebuild** (decision AE-3).
3. **IA-3 · ComparisonBloc per site.** `ComparisonStarted` gets an optional `woundType` (picker offers only that site's checks); new state field `comparisons` (that site's history, matched by image names). The `getComparisons()` `StreamBuilder`s leave `build()` (`comparison_history_screen.dart`, `home_screen.dart`). The A/B picker (`_WoundSelectionCard`, picker sheet, Compare Now) moves as is from Home into `lib/screens/comparison/widgets/compare_picker.dart`.
4. **IA-4 · Interim wound detail container.** `lib/screens/wound_detail/views/wound_detail_screen.dart`: `WoundDetailScreen({required String woundSite, WoundDetailTab initialTab = latest})`, `AppTopBar.detail(title: site)` + a themed `TabBar` Latest / Progress / Compare hosting the **existing** `AnalysisResultsScreen`, `DashboardScreen` (its site dropdown hidden by a flag) and `compare_picker` + history. Sends the per-site events on open; `AnalysisSiteSelected(null)` on close. Replaced in place by the real container (Batches 6–7).
5. **IA-5 · AppTab, 4-tab shell, Upload as a pushed route.**
   - `enum AppTab { home, wounds, appointments, profile }` in `lib/screens/home/app_tab.dart`; `switchTab(AppTab)`; magic indices removed (Home `2`, UploadMain `3`, avatar `5`); title / gradient switches keyed by `AppTab` until the shell rebuild.
   - `IndexedStack`: Home, Wounds (`PastRecordsScreen(showAppBar: false)` until R3), Appointments, Profile. `AppBottomNav` replaces `MainBottomNav` (deleted); icons `home` / `healing` / `event` / `person` with filled active versions.
   - `openUploadFlow(context)` (`lib/screens/upload/upload_flow.dart`) pushes Step 1 in a `Scaffold` with `AppTopBar.detail('New wound check')`. On success: `AnalysisRefreshRequested` + `DashboardRefreshRequested` (realtime is off), `popUntil(isFirst)`, push `WoundDetailScreen(woundSite: <saved woundType>, initialTab: latest)`. The shell never switches tabs, so closing returns to the originating tab.
   - **Cancel (decision AE-2):** back arrow = previous step; an **X** on every step's app bar cancels the whole flow. If a photo has been chosen, X first asks `AppDialog.destructive` "Discard this wound check?" with "Discard" / "Keep editing"; before a photo, X closes straight away. On Reference and BoundingBox the X goes in `MyAppBar` actions; the 57px height must not change (geometry guard).
   - Entry points: Home quick action → `openUploadFlow`; Home site cards and Wounds rows → `WoundDetailScreen`; avatar → `switchTab(AppTab.profile)`.
6. **IA-6 · Home.** `HomeBloc` also takes `AppointmentRepository` and exposes `nextAppointment` (earliest `confirmed`, not past; nullable). The shell sends `HomeRefreshRequested` when Home becomes the current tab (realtime off). Removed from Home: `ComparisonBloc` provider, comparisons `StreamBuilder`, the A/B picker (now in Compare), "Recent comparisons".
- **Tests:** `wound_sites` unit tests; per-site BLoC tests (fake repository, `bloc.stream`; no `bloc_test` dependency); shell widget test (4 tabs, `switchTab(AppTab)`, `AppBottomNav`); `openUploadFlow` tests (success → `WoundDetailScreen` for the saved site; cancel → originating tab; discard dialog only after a photo); geometry guard and gallery smoke test keep passing.
- Unlocks: Batches 4–5, then **R1 App shell**, **R2 Home**, **R3 My Wounds** (see §6).

**Batch 4 — Chips and badges:** `StatusChip`, `AreaTrendBadge` (4 states), `ReviewChip`, `AreaDeltaChip`.
- Unlocks: part of Home and Progress.

**Batch 5 — Content blocks:** `AppAvatar`, `SegmentedControl`, `ListRow`, `WoundThumbnail`.
- Unlocks: **Home** (with Batch 6's sparkline and `AppointmentCard.highlight` from Batch 8, or a temporary appointment section), **Wounds tab**.
- Also unlocks **Profile**, which needs only Batches 1–5. Per CLAUDE.md it is still built in its own place in the order.

**Gate before Batch 6 (all required):**
1. **T-b:** clamping, dropping, the empty-upload stop, the length-dialog error, the EXIF test, and the error → redraw → save bloc test.
2. **T-c:** area-trend rules (`MeasuredAreaTrend`, provisional constants) and mask area with the same-method rule.
3. **T-a manual run:** stored areas on Dashboard and Wound history match pre-extraction values; calibration and box drawing behave as before. Also in `design/release-checklist.md`. ✅ Passed (cm² only; px² by unit tests).
4. The stored-mask check and backfill proposal (9b-1). ✅ **Closed: decided, no backfill (T-c §4).** The read-only storage check is in the backlog.

**Batch 6 — Measurement domain:** `MetricValue`, `WoundSizeChart` (full + sparkline), `CheckListRow`, `DoctorNoteCard` (gallery only). Two commits: **6a** components, **6b** Home finished (decision AM).
- Then **Progress — Wound size** is rebuilt right after 6b (option A: closes the past-photos gap; release checklist).
- **Latest (Outline) moves to after Batch 7**: its photo needs `WoundImageFrame` (Batch 7), so it is rebuilt with Latest — Tissue map and Compare.

**Batch 7 — Tissue and images:** `TissueCompositionBar`, `TissueLegend` + `LegendItem`, `WoundImageFrame`, `FullScreenImageViewer`.
- Layout rule: `TissueLegend` sits above or below `WoundImageFrame` on phones, never beside it (C27).
- Unlocks: **Latest — Tissue map**, **Progress — Tissue**, **Compare**, **Comparison result**. That completes the Wound area.

**Batch 8 — Appointments:** `AppointmentCard`, `SelectChip`, `StatTile` (8a). `StepProgressHeader` moved to the Upload batch (decision AP). Steps: 8a components → 8b backend (decision AP; each part approved before deploying) → 8c Appointments + Home → 8d Book + Booked dialog → 8e Reschedule.
- Unlocks: **Appointments**, **Book appointment** + Booked dialog, **Upload Step 1**, **Analysing / Incomplete**.
- Then the restyle of Reference and BoundingBox, within §7.
- **Upload flow step, Reference: scale-consistency check (decision AN).** Before saving, compare the new `pixelsPerCm` with the wound's previous check: if it differs by **more than 40% (provisional)** while the outlined pixel count barely changed, warn and ask the patient to redraw the reference line (they can still continue). Found in the simulator review: two Leg photos 2 minutes apart had scales of 19.27 and 45.00 px/cm, making a similar outline (91,856 vs 75,636 px) look 85% smaller. The pixel count is known only after segmentation, so the check runs on the result before saving (or compares box pixels on Reference); the exact point is part of that step's plan. Gallery/tests with the Leg values.

**Performance step — Image signing (after Batch 8):** short step, own commits; see `design/release-checklist.md` → Performance for the diagnosis and the order (timing log → parallel signing → `createSignedUrls` batch → mask only when comparing / skip missing files → shared stream only if needed). Ask before changing `packages/wound_repository`.

**Deletions (approved):**
- `compare_progress_screen.dart` and `lib/widgets/`: **done** (`23fe7b1`).
- `app_gradients.dart` goes once App shell, Book appointment and Appointment details no longer import it.
- Old `lib/components/` widgets go as each replacement lands.

Each batch adds its components to the gallery with every variant and state listed in §3.

---

## 9. Decisions and open questions

### 9a. Decision log (review 1, 13 Nov 2026)

| # | Topic | Decision |
|---|---|---|
| 1 | Stitch project | "HealingVision Patient App UI" is the source of truth |
| 2, 3, 5 | Colours | Canvas `#F7FAFF`, primary `#2563EB`, headings `#163B65`, body `#172B4D`. Emerald = good. Accessible text shades `#047857` / `#B45309` / `#B91C1C` |
| 4 | Small text | 12px (`labelSm`) ONLY for chart axis ticks, bottom-nav labels, uppercase overlines. Everything else ≥14px |
| 6 | Tissue colours | Granulation `#DC2626`, slough `#EAB308`, necrotic `#1E293B`. Icons and labels disambiguate from danger |
| 7 | IA | Stitch: 4 tabs Home / Wounds / Appointments / Profile, no centre camera. Wound detail container Latest / Progress / Compare. Site = `woundType`. BLoC work is Batch IA |
| 8 | Wound status | Dropped |
| 9 | Healing status | Latest calibrated check vs one 2–4 weeks earlier (fallback: trend held across the last 3 calibrated checks); never just the last two. `notEnoughData` "Not enough checks yet". Thresholds are constants in one place (values open). "Next photo due" dropped Renamed to `AreaTrend` with measured labels (decision AF). |
| 10 | Area source | Investigated (§7c). Not proven, so box area stays for now. px² state stays visible |
| 11 | Dressing guidance | Kept, with 3 states noGuidance / aiSuggestion / clinicApproved. Needs a data source |
| 12 | Doctor note | Latest = that check's note; Progress = most recent note for the wound. **Revised (review 7):** "Dr. <display name from data>". No surname derivation; null name → the name line is hidden |
| 13 | Unbuilt features | Removed: bell, Message team, Hide wound photos, Data and privacy, Next photo due. Kept: Add to calendar |
| 14 | Mark the wound | App geometry exactly per §7; high-contrast reference-line colours |
| 15 | Steps | 4: Choose → Set scale → Mark → Analyse |
| 16 | Analysing | Indeterminate steps, no % |
| 17 | Copy | Rewrite or drop all unsupported copy (§4e table). "Your clinic reviews every check" only once doctor review is live; until then "Measured by AI. Ask your clinic if you're unsure." |
| 18 | Duplicate screen | Ignored |
| 19 | Profile | Keep existing features in Stitch styling; drop non-existent ones |
| 20 | Terms dialog | Kept |
| 21 | Book | Inline `table_calendar`. Meet link: see I |
| 22 | Comparisons / history | Comparisons removed from Home. **Revised (review 2):** `wound_history_screen.dart` is **kept** as a theme-only screen, reached from Progress → "Progress history" → "View all". It shows only the current site's checks (filtered in `DashboardBloc`, Batch IA 4b) and uses the `lib/measurement/` area helper. When it is designed in Stitch, it is replaced in place |
| 23 | Icons | Built-in `Icons` only |
| 24 | Formatters | `lib/components/formatters.dart`, exported |
| 25 | Theme mode | Light only; `ThemeBloc` stays wired |
| 26 | Elevation | Strictly flat (scrim + border). Appointments top-bar "Book", no FAB |
| 27 | Density | Accepted over 4 blocks on scrolling screens |
| 28 | Deletions | `compare_progress_screen.dart` and `lib/widgets/` deleted (`23fe7b1`); `app_gradients.dart` later |
| 29 | Viewer location | `FullScreenImageViewer` in `lib/components/` |
| 30 | Third-party imports | `fl_chart` and `cached_network_image` allowed in components |
| A | Measurement tests | New Batch T right after Batch 0. Letterbox conversion checked (§7a) |
| B | Stateless rule | Relaxed: ephemeral UI state allowed; never data, BLoCs, repositories or network |
| C | design.md path | CLAUDE.md now references `design/design.md`; file not renamed |
| D | Measurement helper location | `lib/measurement/` (review 2) |
| E | Healing rules | `lib/measurement/area_trend_rules.dart`, pure Dart. Returns `MeasuredAreaTrend { decreasing, noClearChange, increasing, notEnoughData }`. `DashboardBloc` maps it to the component `AreaTrend`. Components never import `lib/measurement/` (review 3) Renamed to `AreaTrend` with measured labels (decision AF). |
| F | Recent checks | Progress shows the 5 most recent checks before "View all", matching the Tissue view's latest 5 + "Show all" (review 3) |
| G | Box clamping | Clamp converted boxes to the image bounds in the `lib/measurement/` conversion; drop empty boxes; gesture maths untouched (review 3). If all boxes are dropped, stop the upload and show "Draw the box over the wound in the photo" (review 4) |
| H | EXIF | Orientation test in Batch T (review 3). Space source read: the Space code does no EXIF handling and relies on Gradio. To be confirmed by the portrait-photo test, tracked in `design/backlog.md` and `design/release-checklist.md` (review 6) |
| I | Online appointment | **Corrected (review 4):** every booking generates a Meet link (`book-slot` always requests one), so `meetLink` is not an online signal. No "Online" label and no Meet link in the Booked dialog or `AppointmentCard` until an appointment-type field exists (backlog) |
| J | `intl` | Allowed in `lib/components/` (review 3) |
| K | Area source | Space source read (review 4, §7c). `total_pixels` is the combined-mask pixel count at the input resolution, so mask area is valid. Adoption rule is in 9b |
| L | Healing thresholds | ±10% for improving / getting worse, at least 14 days between compared checks, 2–4 week window. Provisional constants, commented as such (review 4) Renamed to `AreaTrend` with measured labels (decision AF). |
| M | Tissue "Show all" | Expands in place (review 4) |
| N | Dressing guidance and doctor review data | Later; both in `design/backlog.md` (review 4) |
| O | Cancel "New wound check" | Return to the tab it was opened from (review 4) |
| P | Batch T logic move | Approved for `reference_object.dart` and `UploadBloc`: identical behaviour (except decision G), only call sites change in widgets, no widget-tree, size or gesture changes (review 4) |
| Q | Appointment type | Missing field logged in `design/backlog.md` (review 4) |
| R | Mask area | **Approved (review 5):** mask area (`total_pixels / pixelsPerCm²`) when `tissue_stats` exists and a scale is set; otherwise box area labelled "approx.". Deltas and healing trend only compare checks measured the same way. Before Batch 6: check stored masks and propose a backfill (9b-1) |
| S | Doctor name format | `formatDoctorName` prefixes "Dr. " to the display name from data and returns `null` when absent. Components hide the name line; `ReviewChip` shows just "Reviewed". "—" only for missing numbers (review 7) |
| T | No sample data in components | All displayed data comes from inputs filled from BLoC state; no Stitch sample values or default data in components; sample data only in `lib/dev/`; optional data must render sensibly when missing (review 7) |
| U | Gallery entry point | `lib/dev/main_gallery.dart` (`flutter run -t lib/dev/main_gallery.dart`); no in-app button (review 7) |
| V | `lib/measurement/` types | Dart plus `dart:ui` geometry types (`Offset`, `Size`, `Rect`) accepted; this replaces "pure Dart with own value classes". Still no `package:flutter` imports (review 8) |
| W | Batch T split | T-a pure extraction (behaviour identical, pinned tests); T-b clamping, dropping, empty-upload stop, EXIF test, plus a bloc test that error → redraw → save calls the repository; T-c healing rules and mask area just before Batch 6 (review 8) |
| X | Overlapping boxes | Counted twice by box area today; pinned in T-a, logged in the backlog (moot once mask area is used) (review 8) |
| Y | Batch T timing | T-a committed (`78e91e9`) without a manual run. T-b and T-c are deferred to just before Batch 6, together with the T-a manual run (review 9) |
| Z | Length dialog | Inline error "Enter a length greater than 0 cm" under the field, with icon and text; dialog only (review 9; was 9b-3) |
| AA | Batch 1 component details | Edit profile = `AppButton.tonal`; `SectionHeader.trailingText` in `textSecondary`; no circular `IconTile`; section titles wrap to 2 lines; `AppCard.selected` shows its own `check_circle` (opt out with `showSelectedIndicator: false`); loading buttons read "<label>, loading"; `AppSpacing.buttonPaddingH = 20` (review 10) |
| AB | Batch 2 component details | AppTextField: label above the field (sentence case) + `labelTrailing` slot. StateView: no own card; secondary action + `details` slot; no `illustration`; error tone = warning; `fullPage` works in scrollables. InfoBanner: `banner` / `caption` layouts, bold lead-in title. BrandMark: no tagline inline. Create account copy "Create an account to track your wound healing." Auth after Batch 3, with AutofillGroup + `finishAutofillContext` (review 11) |
| AC | Batch 3 component details | AppTopBar 64px: no logo on title bars; detail back icon `textHeading`, subtitle `bodySm` in normal case; tab roots `headlineSm`, detail `titleMd`; flat, no blur; text scale capped at 1.3. `MyAppBar` (57px) kept on ReferenceObject / BoundingBox. AppBottomNav: generic items + index (no `AppTab`), active = filled icon + primary + bold, no pill, text scale capped at 1.3. AppSheet radius 24, keyboard-safe. Sheets and dialogs stack actions, primary on top. AppDialog: title scrolls with the body, actions pinned except while the keyboard is open; success centred with 56px check circle; standard / destructive left-aligned; theme scrim, no blur. Cancel appointment copy (§6 Appointments) (review 12) |
| AD | Auth rebuild | Plan in §6 Auth: Stitch differences 1–9, copy (privacy line dropped; copy never promises a new account), `AutofillGroup` with `onDisposeAction: cancel` + `finishAutofillContext` on success, fixed copy for BLoC errors, `ForgotPasswordSheet` owns its controller, sign-in validator checks only non-empty, `maybePop` on reset success. Email confirmation is on: Create account returns to Sign in with an `InfoBanner(success)` instead of entering the app (review 12, updated 15 Nov 2026) |
| AE | Batch IA and the R1–R3 rebuilds | (1) `wound_sites.dart` in `lib/screens/home/`, not `lib/measurement/`. (2) Upload cancel: back = previous step; X = cancel the whole flow, with "Discard this wound check?" (`AppDialog.destructive`, "Discard" / "Keep editing") once a photo is chosen; X in `MyAppBar` actions on Reference / BoundingBox, 57px unchanged. (3) Interim wound detail container hosting the existing screens; A/B picker moves to Compare; Progress display fields move to the Progress rebuild. R1: fixed `AppTopBar.brand` on both Home variants. R2: no wound subtitle; one `healing` icon in primary; "<n> wounds" (matches the Wounds tab); sparkline in Batch 6; AI caption "Measured by AI. Ask your clinic if you're unsure." under the carousel; greeting by time of day (morning / afternoon / evening). Interim Home appointment section until Batch 8 (review 13, 15 Nov 2026) |
| AF | Batch 4 component details | StatusChip: tones `primary / neutral / success / warning / danger` (no `info`); `labelMd` 14 in both sizes; Booked primary `event_available`, Completed success `check_circle`, Cancelled neutral `cancel`; "AI suggestion" neutral `auto_awesome`. **Area trend, not healing status:** component enum `AreaTrend { decreasing, noClearChange, increasing, notEnoughData }` and `AreaTrendBadge` (renamed from `HealingStatus` / `HealingStatusBadge`); labels "Getting smaller" / "No clear change" / "Getting larger" / "Not enough checks yet"; the T-c rule (`area_trend_rules.dart`) returns `MeasuredAreaTrend`, which `DashboardBloc` maps 1:1 to `AreaTrend` (distinct names, no import prefix); Progress card heading "Wound size trend". ReviewChip replaces the colour-only dot; review date lives in DoctorNoteCard. AreaDeltaChip: one pattern (arrow + signed value + optional suffix), `DeltaUnit { cm2, px2, percent }`, `DeltaStyle { chip, inline }`, worded semantics (review 13) |
| AG | Batch 5 component details | AppAvatar sm 40 / lg 80, person icon when there's no name, `onChangePhoto` badge, 48px tap area, **no path-based caching** (profile photos are upserted to a fixed path). `initialsOf` skips `bin` / `binti` / `bt` / `a/l` / `a/p`. SegmentedControl: one `tabs` look, `pill` with 48px targets, `overlay` sized exactly like Reference's Zoom/Draw toggle (46px, approved exception; position unchanged). ListRow + ListRowGroup (leading slot, value wraps, destructive). WoundThumbnail 44 / 48 / 56 with `cacheKey` only for never-re-uploaded paths (wound images) (review 14) |
| AH | R1 app shell | Stitch differences 1–10 accepted as proposed: no "Wound Care AI" subtitle; fixed brand bar on both Home variants; bell removed everywhere; no top-bar avatar on Profile; one `AppAvatar` look on all tabs, label "View profile"; tab titles `headlineSm` without logo; "+ New wound" → R3; solid flat bar (C9); Batch 3 nav icons kept. Gradients: option B, removed from the shell, Book appointment and Appointment details (restyle only), `app_gradients.dart` deleted. Home top gap `AppSpacing.md` (review 15) |
| AI | R2 Home | Stitch differences 1–11 accepted: flat greeting card; names from `ProfileState.name`; date-only last check; whole card tappable; plain thumbnail; `metricDisplay` until `MetricValue`; `AreaDeltaChip` + "since"; new-patient copy without "detect tissue types" or "AI-assisted monitoring"; `AppButton.compact` "Book one" → Appointments tab (option A); loading / error `StateView`s; `kDefaultWoundSite` displayed as "Unnamed wound" (no data change). Image caches cleared on sign-out (own commit) (review 16) |
| AJ | R3 My Wounds | Wounds moved to `lib/screens/wounds/` (own commit `b22616e`); Stitch differences 1–10 accepted (thumbnail row until Batch 7, no status chips or Healed section, overline "Your wounds (n)" without icon, no bell, compact tonal "New wound", "Latest check" wording, latest area as row value, plain thumbnail, `StateView`s, flat card). Past check photos: option A, the gap until Batch 6 is accepted and **"Batch 6 check history must land before release"** is on the release checklist. Dates: `created_at` is `timestamptz`, so Wounds formats like Home. No "approx." label. Refresh: shell-owned BLoC, shell-only `RouteAware`, no loading flash, pull to refresh waits (timeout), failed refresh keeps the list + SnackBar on Home and Wounds (review 17) |
| AK | Batch T-b | (1) Separate `clampBoxesToImage`; `uiBoxesToImage` and its T-a tests unchanged (supersedes the "narrowed equivalence tables" part of W). (2) Drop boxes under 1 image pixel after clamping. Stop with "Draw the box over the wound in the photo" and no repository calls when none are left; partly outside boxes save clamped. Old stored checks unchanged in T-b; display-time clamping of old checks without `tissue_stats` is a T-c decision. EXIF decode verified on the save and display paths; manual portrait-photo check for the Space. Length dialog shows "Enter a length greater than 0 cm" with an icon (review 18) |
| AL | Batch T-c | Trend rule as AF plus: fallback's last 3 checks must span ≥ 14 days, percentage first → last of the three; `kAreaTrendTarget` 21 days, tie → older check. Mask area `total_pixels / ppc²` with tissue data and a scale, else box area "approx.". **Every check shows its own value on every screen; the chart breaks the line where the method changes**; change chip and trend use the same-method rule. `AreaSource` (measurement) separate from the component's future `AreaMethod`. Trend provided, shown in Batch 6. No backfill in T-c. Old-check clamping (§3): **option A, don't clamp** old checks at display time (DB-0: 0 boxes off left/top; that count can't see right/bottom overflow) (review 19) |
| AM | Batch 6 | Gate item 4 closed (no backfill). Progress — Wound size right after 6b (A); Latest (Outline) after Batch 7. Two commits 6a / 6b. `MetricValue.method`, `CheckListRow.approximate`, `ChartPoint.approximate` **required**. Caption "Approx., from the box you drew" under the big number. Sparkline: latest run only, first/last labels, summary of that run; y-range at least 20% of the run's mean, centred; no "−20.7% total"; header "Wound size (n checks)". Full chart: x by real date, y from 0, box runs dashed + key "Dashed: approx., from the box you drew", single-point runs show a dot. Mapping `AreaSource` / `MeasuredAreaTrend` → component enums only in the screen-level widget. `DoctorNoteCard` gallery only, no empty state. `CheckListRow` on `ListRow`; first check after a method change: no change, no Baseline. AreaTrendBadge sm per Home wound card. Chart gallery review: nice-step y-axis with unit, inside-aligned date labels, axis labels capped at 1.5, edge padding, method-change divider + label + summary, no-break Latest line. **6b:** "Wound size (n checks)" counts the latest run shown; the Home change chip shows only when the last comparable check used the same method (otherwise hidden; **replaces AL's box − box fallback for the chip**; the trend keeps its rule) and reads "since last check, <date>"; the trend badge wraps under a long name; the card is one button read once (name, trend, area, change, details; the sparkline summary isn't read); `MetricValue` shows both "No scale set" and the approx. caption for px² (always box-based) (review 21) |
| AN | Progress — Wound size rebuild | In the Progress body (`dashboard_screen.dart` rebuilt in place; one `CustomScrollView`, history as a lazy `SliverList`). Trend card "Wound size trend" (`AreaTrendBadge`, `MetricValue`, chip since last check), full `WoundSizeChart` (oldest → newest), AI caption in Home's caption style (`InfoBanner` caption layout), "Check history" newest first with `CheckListRow` + `ReviewChip` "Awaiting review". Rows from the shared `changeBetween` / `checkRowsOf` (Home's summary uses `changeBetween` too); oldest check = Baseline; first after a method change = no change, no Baseline. **Tap opens that check:** `AnalysisResultsScreen(check:)` (option A) pushed with `AppTopBar.detail` and the BLoCs passed via `BlocProvider.value`; in check mode every value comes from that check (overlay, tissue map, and an area header), and actions on the latest check (pull to refresh, Try again) are hidden. The push is awaited and the list refreshes only if the check view returns "changed" (it never does yet); **no didPopNext reload**; uploads unchanged. `DashboardBloc` refresh keeps the loaded list (only listener after this: the Progress body). Latest tab's old "Progress History" section removed now (one history until the Latest rebuild). `wound_history_screen.dart`, `historyAreaLabel` and its test deleted; Batch 7's Wound history theme pass dropped. Tissue view hosts the existing timeline, token-level restyle, until Batch 7. Closes the release item "Batch 6 check history must land before release". Measurement → component mapping in **`lib/screens/shared/area_mapping.dart`** (used by Home, Progress and the check view). **Undated checks:** last in the history, never Baseline, left off the chart, and never compared by `changeBetween` (as current or previous) on Progress or Home. **Simulator review:** the trend uses **only the latest run** (same checks as the sparkline and chip; Leg case: older box checks + 2 mask checks 2 minutes apart → "Not enough checks yet"); the sparkline and "View wound details" pinned to the card bottom together, so a shorter card's spare carousel height goes between the area and the graph (option B); sparkline last label flush right (row uses spaceBetween, no side inset); dates and times use no-break spaces in the shared formatters; sparkline last label right-aligned under the last point. Follow-up styling: **flat `chartFill` tint (primary at 8%) under solid runs, dashed (box) runs unfilled, no gradient**; `AreaDeltaChip` chip style gets a **1px outline in its tone** (`StatusChip.borderFor`, new `successBorder` / `warningBorder` / `primaryBorder` tokens); the change reads **"2.1 cm² smaller since 7 Oct"** (words instead of a sign; `formatDateCompact` omits the year in the current year; replaces "since last check, <date>"). Chip after a big scale change: **option A** (kept; fixed at the source by the Upload scale-consistency check) (review 23) |
| AO | Batch 7 | Split 7a components → 7b Latest / check view → 7c Progress Tissue, Compare, comparison result → 7d real container + My Wounds photo + cleanup, stop after each. **Tissue colours (C1):** match the Space's hue, not its 40% mix: `tissueGranulation` #DC2626 and `tissueNecrotic` #1E293B kept, **`tissueSlough` → #FACC15**; every legend swatch and bar segment gets a thin darker outline (`tissue*Edge`: #991B1B, #A16207, #0F172A) so yellow stays visible on white (slough fill 1.5:1 on white fails; its outline 4.9:1 passes). Labels "Healthy (granulation)", "Slough (yellow, soft)", "Dead tissue (necrotic)"; no diagnostic wording; no in-bar text; segments under 5% drawn as a ≥3pt sliver, 0% not drawn; percentages rounded to whole numbers by largest remainder so they sum to 100. **`bestK == 1` is a real result** (the Space keeps K = 1 when colour variation ≤ 50 or no K reaches silhouette 0.25, e.g. a uniform wound): shown as-is, no low-confidence state, no retake prompt. **C2:** the stored pixel-ratio `sizeChangePct` is saved but not shown; Compare shows the `changeBetween` change. **C3:** overlay in two neutral colours (primary, slate), three labelled cases (earlier check only / later check only / both; overlap drawn as both fills combined, with a non-colour cue decided in 7c), caption "The photos may be framed differently, so this is a rough guide."; past comparisons redrawn from their masks so all overlays use the new colours. **C4:** placeholder dressing and doctor-note sections removed from Latest. **cacheKey** for all three wound images (original, overlay, tissue map), keys include the stored file name; **any feature that rewrites overlay or tissue-map files must change the key.** **7c (Progress Tissue, Compare, comparison result):** Progress → Tissue = compact `TissueCompositionBar` rows for checks with tissue data, newest first, "Latest" tag on the newest, tap opens the check; "n earlier checks have no tissue breakdown." when some lack data; `StateView.empty` "No tissue breakdown yet" / "Newer checks include a tissue breakdown." when none have it; `tissue_view.dart` deleted. Compare picker rebuilt (A / B slots with photo, date and own area; "Compare checks"; "These checks were measured differently, so the change isn't shown." when A and B differ in method or unit; "Past comparisons" via `PastComparisonRow`). Comparison result rebuilt: photos with own areas, earlier → later area + `comparisonChange` (cm² and %), tissue maps + key + compact bars ("not available" per side), outline overlay with "Earlier check only" / "Later check only" / "Both (striped)", the rough-guide and "Measured change only" captions; the stored `sizeChangePct` is never shown. Overlay colours: `compareEarlier` (primary), `compareLater` (slate), `compareBoth` (mix) with stripes in the overlap; primary vs slate is only ~1.1:1, so the later-only fill is also dotted (legend "Later check only (dotted)") and the three fills differ by pattern (plain / dots / stripes); the old `overlayHealed` / `overlayRemaining` tokens removed; no masks → "The outline overlay isn't available for these checks." `ComparisonBloc` events unchanged; two fixes in it: Past comparisons count as loaded only once the site's checks are known (before, the saved list arrived first, was filtered against no checks and briefly read "No comparisons yet"), and Remove on A / B keeps the saved list (it was dropped). If the checks fail to load, comparisons show "Couldn't load comparisons". A saved comparison whose checks aren't loaded still shows, without a change. `WoundImageFrame`: frames under 160pt tall show the no-image / error message as an icon only (text kept in semantics, retry as an icon button), so the A / B frames never overflow. **7d (wound detail container, My Wounds cards):** Container rebuilt in place: `AppTopBar.detail` with the site's display name (`woundSiteLabel`, so "Unnamed wound" for the default site) and subtitle "Latest check: [date]" from the site's newest dated check in `DashboardBloc` (hidden without one; updates when a new upload lands; date only, no time, to keep the header short at large text). Tabs = `SegmentedControl.tabs` Latest / Progress / Compare, **no swiping** (it would fight image pinch-zoom and chart dragging); each tab is built on first open, then kept alive (`IndexedStack`; hidden tabs have tickers and semantics off), so switching back doesn't reload or lose scroll. `TabBar` / `TabController` removed. Site events on open and the Analysis reset on close unchanged; closing still refreshes the shell tab it was opened from (decision AJ, tested for Home and Wounds). `WoundSiteListCard` rebuilt in place: 16:10 `WoundImageFrame` (latest photo, cover, no viewer, no Hero; "Try again" reloads the list), then name, "Latest check: [date]" (hidden without a date), latest area and chevron; the whole card is one tap target and one screen-reader node. Area kept (AJ, not in Stitch): "approx." for box areas, px² when uncalibrated, "—" when the latest check has nothing measured (`hasMeasuredArea`, never "0 cm²"); spoken "Area approximately …" / "Area not available". No status chip, no Healed section, no photo tint. **7b (Latest / check view):** `AnalysisResultsScreen` rebuilt in place; Latest = the same view given AnalysisBloc's latest check (pull to refresh), a check from Progress = no pull to refresh. Every value from the one check, looked up again in `DashboardBloc` by its stored file name so "Try again" uses fresh signed links. Top: `MetricValue` + change since the previous same-method check (`checkRowsOf`, `CheckRow.previous` gives the "since" date), `ReviewChip` "Awaiting review". `SegmentedControl.pill` Photo / Outline / Tissue map (default Outline, else Photo; missing images unavailable) above one `WoundImageFrame` (contain, 4:3, cache keys `woundImageCacheKey` / `woundOverlayCacheKey` / `woundTissueMapCacheKey`, hero tag per file + view, tap → viewer, retry reloads Analysis + Dashboard). Tissue map view: `TissueCompositionBar.full`, or the map key without % + the neutral not-available note. AI caption. Disclaimer banner, dressing and doctor-note placeholders removed (C4). Container (7d): each tab built lazily on first visit, then kept alive. **Hero tags** unique per stored file **and** view: `woundImageHeroTag(fileName, WoundImageView)` (photo / outline / tissueMap / overlay; a comparison overlay uses both file names); replaces URL-based tags (the comparison screen's `tissue_display_placeholder` could appear twice). **Compact tissue row:** no "Healthy 78%" headline (read as a healing score); a mini bar plus all three percentages with their tissue names ("Granulation 78%", "Slough 18%", "Necrotic 4%"), wrapping at large text; spoken with the full labels; no tap-to-expand (review 25) |
| AP | Batch 8 — Appointments, video calls, reschedule (stakeholder answers + plan **approved 16 Nov 2026**) | Two appointment types, **In clinic** and **Video call**, using the **same slots** (`get-slots` unchanged). Type is **optional everywhere** (missing = `in_clinic`), because the deployed edge functions also serve the live `phase2` app. The patient is a **guest** (their sign-in email, taken server-side from the JWT) on the clinic Google Calendar event for both types, sent with `sendUpdates=all`; booking shows "We'll send a calendar invite to [email]." (PDPA / privacy-notice wording: backlog). **Google Meet only** (`conferenceData`, `hangoutsMeet`) and only for video calls. **Clinic info:** a single-row `clinic_settings` table (name, address, phone, maps URL); RLS: authenticated users can SELECT, nobody can write from the app; the app and the edge functions both read it; `book-slot` copies the address onto in-clinic appointments at booking time. Booked dialog: "We've sent a calendar invite to [email]"; **"Add to calendar" only when `inviteSent` is false**. "Join call": always visible on upcoming video calls with a link, hidden on past ones; "The link is in your calendar invite" when `meet_link` is null. Reschedule: new `reschedule-slot` edge function (verifies the JWT and ownership; confirmed, future appointments only; the same slot is refused) that **patches** the existing event so the Meet link and guests stay; patient RLS stays "status → cancelled only". `cancel-slot` adds `sendUpdates=all`. **Double booking:** partial unique index on the appointment's slot time `WHERE status = 'confirmed'` (8b migration); `book-slot` and `reschedule-slot` write / claim the row first, then create / patch the Calendar event, and roll the row back if Google fails; a unique violation maps to "That time was just taken…". Also approved: `AppointmentRepository.getAvailableSlots`, deleting the unreachable `appointment_details_screen.dart`, the emergency banner on both tabs, `StepProgressHeader` moved to the Upload batch. Split 8a components → 8b backend (each part approved before deploying) → 8c Appointments + Home → 8d Book + Booked dialog → 8e Reschedule. Supersedes decision I once the type column lands |
| AQ | 8c — Appointments screen + Home next appointment (plan **approved 17 Nov 2026**) | (1) **"Past", never "Completed"**: `AppointmentCardStatus { booked, today, past, cancelled }`; ended `confirmed` rows and DB `completed` rows both show **Past** (neutral, `history`). (2) `StatusChip(outlined: true)` (1px `borderFor(tone)`), used by `AppointmentCard` only. (3) List card keeps the date badge with a short line **"Thu · 10:30 AM"**; the Home highlight (no badge) shows **"Thu, 23 Oct 2026 · 10:30 AM"**; in-clinic list cards add the address ("In clinic · <address>"). (4) **Time:** `date` + `time` are clinic time (+08:00) → an exact instant (`lib/screens/appointment/appointment_time.dart`); shown in the phone's local time. **Upcoming/Past boundary is the END** (start + 1 hour, the slot length): an in-progress appointment stays Upcoming with "Today" and keeps Join call / Directions; same rule for Home's next appointment. (5) `AppointmentBloc` is created by `AppShell` (shared by the tab, the top-bar **Book** and Home's "Book one", which now opens the Book screen directly). (6) Home: `AppointmentCard.highlight`; tap → Appointments tab; actions Join call (video with a link) or Directions (in clinic), plus Call clinic; no Cancel / Message team. (7) Directions: `clinic_settings.maps_url`, else a Google Maps search for the address; hidden with neither. Call clinic hidden without a phone. (8) Cancelled appointments (even future) go to Past; Upcoming soonest first, Past newest first. (9) Copy: empty Upcoming "No upcoming appointments" / "Book a check with your clinic." + "Book"; empty Past "No past appointments" / "Past and cancelled appointments will appear here."; load error "Couldn't load your appointments" / "Check your connection and try again." / "Try again"; cancel SnackBars "Appointment cancelled." / "Couldn't cancel the appointment. Try again."; link failure "Couldn't open that on this phone."; emergency banner on both tabs. **Refresh** (realtime off): reload after a successful cancel, on switching to the tab and on returning from Book; Home reloads when its tab is shown (existing shell refresh). Errors are an `AppointmentFailure` kind in the state; raw messages are never shown. Reschedule waits for 8e. |
| AR | 8d + 8e — Book, Booked dialog, Reschedule (plan **approved 17 Nov 2026**) | (1) **`BookingCubit`, screen-scoped** (one per visit to Book / Reschedule): type, clinic day, free times, chosen time, submit and result; stale slot responses are ignored. `AppointmentBookRequested`, `booking` / `bookSuccess` and `AppointmentFailure.book` are removed from `AppointmentBloc`. (2) **Calendar day cells:** ≥48pt tall and the whole cell is the tap target, but each is 1/7 of the card wide (**~44pt on iPhone SE**) — a **deliberate exception to the 48pt rule** (meets the 44pt iOS minimum); day numbers scale at most 1.5×. Built in plain Flutter (table_calendar can't announce "unavailable" / selected). (3) **Days:** today (clinic date) to +90 days; **same-day allowed**, times that have started are hidden (get-slots doesn't drop them), **no lead time**; weekends follow get-slots (the calendar blocks none). (4) **Time:** slots are clinic time (+08:00) and are sent as such; labels and summaries show the phone's local time. (5) **Book:** type In clinic (default) / Video call; invite line "We'll send a calendar invite to <email>."; profile without name or phone → warning banner, Confirm disabled. **Booked dialog:** date/time row; "In clinic" + clinic, address or "Video call" + "Join from Appointments or your calendar invite."; "We've sent a calendar invite to <email>." when `inviteSent`; "Add to calendar" only when not; Done (also close / tap outside) closes the dialog and the screen, and the list reloads. (6) **Reschedule:** the same screen with a fixed type (read-only row), "Currently: <date> · <time>", the current time never offered, "Confirm new time", line "We'll send the updated invite to <email>."; success → "Appointment rescheduled" (no Add to calendar), Done returns to the list, which reloads; Home picks it up when its tab is shown. Reschedule on upcoming list cards only, hidden once started or without a calendar event. (7) **Copy:** slot taken (book) "That time was just taken. Choose another time." (time cleared, times reloaded); slot taken (reschedule) "That time was just taken. Your appointment is still on <date> · <time>." (original unchanged); "Couldn't book the appointment. Try again." / "Couldn't move the appointment. Try again."; times "Checking free times…", "No free times on this day" / "Try another date.", "Couldn't load free times" + "Try again"; "Choose a date to see free times." Raw errors are never shown. |
| AS | 6a — one shell per sign-in (approved 18 Nov 2026) | **`app_view` is the only owner of signed in / signed out.** Its listener fires only on a real status change (the user stream re-emits the same user, e.g. twice at launch): it pops every pushed route (sign-up, Book, wound detail, viewer…) to the home screen, then on sign-in starts `AnalysisBloc` / `DashboardBloc`, on sign-out or session expiry clears them (so the next account never sees the previous one's lists). Sign-in / sign-up no longer push `AppShell` (that built 2–3 shells and removed the home screen); "Create account" is pushed over Sign in, its "Sign in" pops back, and after sign-up the confirm-email Sign in replaces it. `AppShell` has no "not signed in" branch and no post-frame start fallback, so it and its tab blocs (Profile, Home, Wounds, Appointments) exist once per sign-in. Starting Analysis / Dashboard while loaded is a no-op; a clear resets state before cancelling the old subscription; refresh keeps its own event. Result: 4 wound streams per launch / sign-in (Analysis, Dashboard, Home, Wounds). |
| AT | Profile restyle (plan **approved 18 Nov 2026**) | Name (required), phone (required: digits, spaces, `+`, `-`; 7–15 digits; "Enter a phone number, e.g. +60 12-345 6789.") and optional date of birth are edited on a **pushed Edit profile screen**, opened from "Edit profile", any Personal details row, the missing-details banner, and **Book's "Go to Profile"** (closes Book, Profile tab, Edit profile; the next Book sees the saved values). ProfileBloc **saves first, then shows** the new values (save status idle/saving/saved/failed; "Your details are saved." / "Couldn't save your details. Try again.", typed values kept); values trimmed; date of birth parsed from the 3 old formats and stored as `yyyy-MM-dd` or **null** (the column is a `date`: `''` was rejected, so saves without a date of birth used to fail silently). `clinic_location` is written back as loaded. Photo: shown at once, a failed upload restores the old one ("Couldn't update your photo. Try again."); picker errors "Couldn't open your photos."; no cacheKey (decision AG). "My clinic" dropped (one clinic). Sign out: `AppDialog.destructive` "Sign out?" / "You'll need to sign in again to see your wounds and appointments." → `ProfileSignOutRequested` → app_view (decision AS); failure "Couldn't sign out. Try again.". Change password: readable errors only; doesn't pop itself (sign-out closes everything). Live check 18 Nov 2026: `authenticated` has column INSERT/UPDATE on all `users` columns; RLS insert/select/update own row only. |
| AU | Upload flow (plan **approved 18 Nov 2026**; b1 and b2 built) | **Prerequisites:** EXIF and pixel units consistent (see Upload flow). **Regression guard first** (`0d23261`): real Set scale + Mark screens + UploadBloc on a 393×852 surface, landscape and EXIF-6 fixtures; pins ppc, Mark body size (UI image size), boxes in image px, box area, mask area; stable keys on the measurement widgets. **Step indicator:** `StepProgressHeader` (C23) on Step 1 and Analyse; **Set scale and Mark show it only as the `MyAppBar` subtitle** (no layout row over the measured areas). **Double submit:** Analyse disabled while saving; `UploadBloc` ignores a second `UploadSaved`; b2 **blocks** back during analysis and saving (cancel can't withdraw a sent request). **Scale check (b2):** compare with the most recent previous check of the same site when both have a scale and an AI mask count; warn when the scale changed by **>40%** while the mask pixel count stayed within **±15%**; after analysis, before saving: "Redraw reference line" (keeps the AI result, no re-run; the check runs again and the dialog shows again if it still fires) or "Save anyway" (always available). **Retry** re-sends the same photo and boxes. **HEIC:** image_picker_ios 0.8.13+1 converts non-JPEG/PNG/GIF (incl. HEIC) to a full-size JPEG (`UIImageJPEGRepresentation(image, 1)`, no scaling without maxWidth/maxHeight); confirm on device. |
| AV | Android readiness (18 Nov 2026; built, not yet run on Android: no SDK on the dev Mac) | **Build:** Google Services plugin removed (no Firebase); **AGP 8.11.1 + Gradle 8.14** (Flutter 3.41.5 template pair, official API 36 support), Kotlin 2.1.0; **minSdk 26** (Android 8.0, the FYP minimum; was Flutter's 24), targetSdk 36 / compileSdk 36 from Flutter. **Orientation:** portrait only on phones (`lockPortraitOnPhones` in `main.dart`, shortest side < 600; iPhone landscape removed from Info.plist; iPad and tablets not locked). **Mark:** when the body size changes, boxes are cleared with "The screen changed size; draw the box again." (an overlay; §7 sizes unchanged), since Android 16 ignores orientation locks on large screens. **Gallery (Android only):** non-JPEG/PNG picks (HEIC/HEIF, WebP) are re-encoded to a full-size JPEG on API 28+ via `verdasense/photo` in `MainActivity.kt` (`ImageDecoder`, EXIF orientation applied to the pixels, quality 100); on API 26–27, or if conversion fails, "This photo format isn't supported. Choose a JPEG photo." (`gallery_photo.dart`). A non-dismissible "Preparing photo…" dialog shows only while a conversion runs. iOS unchanged. **Set scale:** bottom container in `SafeArea(top: false)` (approved; the button clears the nav bar / home indicator, so the image area is shorter by the bottom inset on device; stored values unaffected, guards green). **Calendar:** `<queries>` INSERT entry for add_2_calendar. **Book / Reschedule:** back blocked while submitting (`PopScope`), so the result dialog isn't lost. Release signing skipped; #10–12 in `design/backlog.md` (Android cleanup). |
| AW | Stage 8: doctor notes in the patient app (plan approved 7 Dec 2026; FR_REC_04, FR_DSH_06) | **Data:** `DoctorNote` + `WoundRepository.watchDoctorNotes()` (owner approved the interface change): `doctor_notes` stream filtered by `patient_id` (realtime, doctor-site migration 0004), names from `doctors.display_name` in one lookup; RLS already allows both (0001, 0003), no SQL. **Bloc:** `DashboardBloc` holds `notesByCheckId` (one stream, used by Latest and Progress); a notes failure only logs (checks stay "Awaiting review"); cleared on sign-out, resubscribed on refresh. Mapping in `lib/screens/shared/review_mapping.dart`. **Owner decisions:** (A) name = the **author** (`doctor_id`) on the card and the chip, never the editor; date = `updated_at` (last edit). (B) Progress shows the note of the **newest check that has one** (undated checks last). **UI:** Latest: `ReviewChip(reviewed, author)` + `DoctorNoteCard` just above the AI caption; Progress (Wound size): `DoctorNoteCard` right after the trend card, before the chart; each `CheckListRow` reviewed / awaiting. No card without a note. **Known differences from Stitch (accepted 7 Dec 2026):** Latest shows two chips (top "Reviewed · Dr. <name>" and the card's own "Reviewed"); icon `medical_services_outlined`, not Stitch's stethoscope (not in Material Icons; no new dependency); Latest title "From your clinic" (Stitch "Note from your clinic"); byline "Dr. <name> · <date>" (Stitch Progress "Reviewed 7 Oct"), plain text (Stitch italic quote); Stitch's "Your clinic reviews every check." not used (not every check is reviewed). |

### 9b. Still open

None of these block Batch 0 (theme) or Batch T (measurement tests).

1. **Masks for older checks:** ✅ closed for the gate (no backfill, T-c §4); storage check in the backlog. *(Original note kept below.)* Mask area is approved (decision R).
   - **Check (read-only):** are masks for older checks stored in Supabase storage at `{userId}/segmentation_mask/{imageName}_mask.webp`?
     - The repo has written masks to that path since the initial commit (`3699aa8`, 1 Apr 2026). So most checks *should* have one, but the stored objects themselves haven't been checked.
     - Also confirm each stored mask's size matches its original image (§7c says it should).
   - **If they are stored**, propose a one-time backfill. It computes mask pixel count → mask area for old checks, so each wound's history uses one method:
     - **Script:** a one-off admin script outside the app (e.g. Dart CLI or Python, run manually). For each wound row with `tissue_stats == null`, it downloads the mask, counts non-zero pixels, and writes the count to a new nullable column (e.g. `mask_pixels`) or into `tissue_stats.total_pixels`.
     - **Dry run first:** report the counts, mismatches and missing masks, and touch nothing.
     - It needs a DB column or JSON shape decision and touches the repository model, so the full plan comes to you for approval.
   - **If they aren't stored**, the per-wound "same method" rule stands: box area for any comparison that includes an old check.
2. **Rotation (EXIF) check:** moved to `design/backlog.md` ("Portrait photo rotation (EXIF) test") and `design/release-checklist.md`. Deadline: before the upload-flow restyle or at the first real-device test, whichever comes first. Not a blocker for Batch 0.
