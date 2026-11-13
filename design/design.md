---
name: VerdaSense
colors:
  surface: '#f9f9ff'
  surface-dim: '#cadaff'
  surface-bright: '#f9f9ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f1f3ff'
  surface-container: '#e8edff'
  surface-container-high: '#e0e8ff'
  surface-container-highest: '#d7e2ff'
  on-surface: '#041b3c'
  on-surface-variant: '#434655'
  inverse-surface: '#1d3052'
  inverse-on-surface: '#edf0ff'
  outline: '#737686'
  outline-variant: '#c3c6d7'
  surface-tint: '#0053db'
  primary: '#004ac6'
  on-primary: '#ffffff'
  primary-container: '#2563eb'
  on-primary-container: '#eeefff'
  inverse-primary: '#b4c5ff'
  secondary: '#3f608c'
  on-secondary: '#ffffff'
  secondary-container: '#aacbfd'
  on-secondary-container: '#345581'
  tertiary: '#006058'
  on-tertiary: '#ffffff'
  tertiary-container: '#007b71'
  on-tertiary-container: '#b3fff3'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dbe1ff'
  primary-fixed-dim: '#b4c5ff'
  on-primary-fixed: '#00174b'
  on-primary-fixed-variant: '#003ea8'
  secondary-fixed: '#d4e3ff'
  secondary-fixed-dim: '#a8c8fa'
  on-secondary-fixed: '#001c3a'
  on-secondary-fixed-variant: '#254872'
  tertiary-fixed: '#89f5e7'
  tertiary-fixed-dim: '#6bd8cb'
  on-tertiary-fixed: '#00201d'
  on-tertiary-fixed-variant: '#005049'
  background: '#f9f9ff'
  on-background: '#041b3c'
  surface-variant: '#d7e2ff'
typography:
  headline-lg:
    fontFamily: Inter
    fontSize: 30px
    fontWeight: '700'
    lineHeight: 38px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
    letterSpacing: -0.015em
  headline-sm:
    fontFamily: Inter
    fontSize: 20px
    fontWeight: '600'
    lineHeight: 28px
    letterSpacing: -0.01em
  title-md:
    fontFamily: Inter
    fontSize: 17px
    fontWeight: '600'
    lineHeight: 24px
    letterSpacing: -0.01em
  body-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Inter
    fontSize: 15px
    fontWeight: '400'
    lineHeight: 22px
  body-sm:
    fontFamily: Inter
    fontSize: 13px
    fontWeight: '400'
    lineHeight: 18px
  metric-display:
    fontFamily: Inter
    fontSize: 28px
    fontWeight: '600'
    lineHeight: 34px
    letterSpacing: -0.02em
  label-md:
    fontFamily: Inter
    fontSize: 13px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.01em
  label-sm:
    fontFamily: Inter
    fontSize: 11px
    fontWeight: '500'
    lineHeight: 14px
    letterSpacing: 0.02em
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1.25rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system is engineered for patient-facing mobile clinical AI monitoring, specifically bridging post-operative wound care between patients and hospital specialists. The emotional tone is clinical, deeply reassuring, and precise—deliberately steering clear of casual wellness, fitness tracker aesthetics, or lifestyle gamification. It projects the quiet authority, cleanliness, and safety of an institutional hospital-grade medical device.

The visual style is strictly flat, architectural, and restrained:
- **No drop shadows, zero gradients, and no glassmorphism.** Depth is established solely through crisp 1px structural borders and pure white cards seated on an ultra-light, clinical cool canvas.
- **Cognitive decluttering:** Screens observe a strict density cap of maximum four content blocks per viewport, avoiding cognitive overload for recovering patients.
- **Single Path of Action:** Every screen designates exactly one unambiguous primary action to eliminate hesitation or recovery anxiety.

## Colors

The palette is anchored in hospital-grade clinical hues designed for high legibility and calming assurance under varying lighting conditions:

- **Canvas Background (`#F7FAFF`):** An engineered ultra-light clinical blue tint that reduces eye strain compared to stark white while maintaining immaculate hygiene aesthetics.
- **Surfaces (`#FFFFFF`):** Pure white flat card containers, contrasting gently against the canvas background without elevation shadows.
- **Primary Brand / Action (`#2563EB`):** Reserved exclusively for active touch targets, key confirmations, and primary selection states. Never used decoratively or over large flood surfaces.
- **Heading Text (`#163B65`):** Deep clinical navy providing uncompromising legibility, institutional trust, and stark visual hierarchy over lighter text tiers.
- **Body Text (`#172B4D`):** High-contrast neutral slate for instructions, clinical metrics, and diagnostic explanations.
- **Secondary / Supporting Text (`#64748B`):** Calibrated slate for metadata, labels, and timestamps.
- **Borders & Dividers (`#E2E8F0`):** Precise 1px borders defining all interactive and container perimeters.
- **Clinical Feedback Tiers:**
  - *Optimal/Healing:* Muted Clinical Emerald (`#059669` text on `#ECFDF5` background).
  - *Observation Needed:* Calm Ochre (`#D97706` text on `#FFFBEB` background).
  - *Clinical Attention Required:* Controlled Crimson (`#DC2626` text on `#FEF2F2` background).
  - Never convey status with color alone; always pair with an explicit icon and descriptive, calm clinical prose.

## Typography

The typography relies entirely on **Inter** to ensure maximum legibility across clinical documentation, optical camera instructions, and wound size measurements.

### Formatting Rules & Strict Conventions
- **Dates:** Must follow the rigid medical appointment syntax: `"14 Oct 2026"` (DD Mon YYYY). No numeric slashes or localized ambiguities.
- **Times:** Must format in 12-hour caps with space before meridiem: `"10:30 AM"`.
- **Wound Measurement Metrics:** Must display numerical values paired with proper square unit formatting: `"18.4 cm²"`. The metric uses `metric-display` for values and `body-sm` in `#64748B` for unit qualification.
- **Hierarchy Enforcement:** Headings are rendered exclusively in `#163B65` with deliberate negative letter spacing to provide a crisp, authoritative anchor. Body text sits in `#172B4D` with open line heights to maintain ease of reading during recovery.

## Layout & Spacing

The layout is built around mobile-first usability for recovering patients who may experience tremor, bandages, or reduced mobility.

- **Grid Architecture:** Single-column fluid layout bounded by a `1.25rem` (20px) outer canvas margin. On tablet displays, content is centered within a maximum container width of 560px to preserve comfortable one-handed scan paths.
- **Density Cap:** No screen may exceed **4 primary content cards/blocks** per view. If additional secondary data exists, it must be accessed via progressive disclosure or sequential workflows.
- **Rhythm & Touch Targets:**
  - Component internal padding strictly uses `space-md` (16px) or `space-lg` (24px).
  - Vertical stacking between distinct cards uses `space-md` (16px).
  - Interactive targets (buttons, inputs, bottom navigation tabs) must maintain a minimum bounding box of 48×48px.

## Elevation & Depth

This design system operates on a zero-shadow, zero-blur clinical philosophy. 

- **Flat Spatial Architecture:** Avoid all blur filters, colored drop shadows, and layered skeuomorphic glows. The hospital aesthetic relies on structural boundary discipline rather than simulated lighting.
- **Low-Contrast Structural Outlines:** Hierarchy is delineated purely through:
  - Surface separation: `#FFFFFF` card containers rested over the `#F7FAFF` backdrop.
  - Boundary definitions: Crisp 1px solid borders using `#E2E8F0` across all cards, inputs, and modals.
- **Elevated Camera Exception:** The sole visual elevation exception in the application is the central bottom navigation camera capture action, which uses an uncluttered, high-contrast structural ring and an intentional solid contrast offset rather than a diffuse shadow to indicate prominence.

## Shapes

The shape vocabulary uses an exact, uniform **12px (`0.75rem`) border radius** across all primary UI cards, form inputs, feedback banners, and standard buttons. 

- **12px Radius:** Applied uniformly to all cards, interactive panels, alert banners, and image viewports to soften clinical tension without feeling playful or toy-like.
- **Full Pill (`9999px`):** Reserved exclusively for status indicators, metric tag chips, and the central bottom bar camera circle.

## Components

### Buttons
- **Primary Button:** `#2563EB` solid fill, `#FFFFFF` Inter 15px SemiBold text, 12px border radius, 50px height. Full-width on mobile viewports. Only one primary button per screen.
- **Secondary Button:** `#FFFFFF` background, 1px solid `#E2E8F0`, `#163B65` Inter 15px SemiBold text.
- **Destructive / Caution Button:** `#FFFFFF` background, 1px solid `#FCA5A5`, `#DC2626` text.

### Cards & Surfaces
- Flat `#FFFFFF` fill, 1px solid `#E2E8F0`, 12px border radius, 16px or 20px internal padding.
- No shadows. Division inside cards occurs through `1px solid #F1F5F9` rules.

### Status Indicators (Icon + Descriptive Prose)
- Strictly forbids bare colored dots or color-only tags.
- Composed of an enclosed pill tag with a solid clinical vector icon (e.g., check-circle, alert-circle, clock) alongside reassuring, explicit text:
  - *Normal Healing:* Green shield icon + "Healing normally as expected"
  - *Review Pending:* Amber clock icon + "Awaiting clinician review"
  - *Follow-up Advised:* Blue calendar icon + "Follow-up requested by care team"

### Medical Metric Card
- White flat surface (12px radius, 1px `#E2E8F0` border).
- Top: Category label (`label-sm`, `#64748B`, uppercase).
- Center: Numerical metric (`metric-display`, `#163B65`) with formatted unit (`cm²`, `%`, `days`).
- Bottom: Timestamp formatted strictly as `"14 Oct 2026, 10:30 AM"`.

### Form Inputs & Checkboxes
- **Input Fields:** 48px height, 12px radius, `#FFFFFF` background, 1px solid `#CBD5E1`. Active focus state transitions border to 1.5px `#2563EB` with no glow. Placeholder text in `#94A3B8`.
- **Checkboxes & Radios:** 20×20px square with 4px radius (checkbox) or circular (radio), 1.5px `#CBD5E1` border. Checked state fills with `#2563EB` housing a crisp white icon.

### Navigation: Persistent Mobile Bottom Bar
- Height: 64px + safe area inset. Flat `#FFFFFF` background with a continuous `1px solid #E2E8F0` top border.
- Layout: 5 item slots evenly distributed:
  1. **Home** (Icon + label, `#64748B`, `#2563EB` when active)
  2. **Wounds** (Icon + label)
  3. **Capture (Camera)**: Center circular action button (54×54px), `#2563EB` solid fill, white camera aperture icon, seated in a white rim cut into the top border.
  4. **Appointments** (Icon + label)
  5. **Profile** (Icon + label)
- Active labels display in `#2563EB` with `label-sm` weight; inactive labels sit in `#64748B`.