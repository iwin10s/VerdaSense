import 'package:flutter/painting.dart';

/// Colour tokens for VerdaSense (design/component_inventory.md §2b).
///
/// Widgets never use raw colour literals; they use these tokens (directly or
/// through `Theme.of(context).colorScheme`).
abstract final class AppColors {
  // Surfaces
  static const Color canvas = Color(0xFFF7FAFF); // Scaffold background
  static const Color surface = Color(0xFFFFFFFF); // Cards, sheets, inputs, nav bar
  static const Color surfaceSubtle = Color(0xFFF1F3FF); // Tonal fills, segmented track
  static const Color surfaceSelected = Color(0xFFEFF4FF); // Selected rows, icon tiles

  // Primary (actions and active state only)
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryPressed = Color(0xFF1D4ED8);
  static const Color onPrimary = Color(0xFFFFFFFF);

  /// Primary used on dark (inverse) surfaces, e.g. a SnackBar action.
  /// Tailwind blue-300; ~7:1 on [textBody].
  static const Color primaryOnDark = Color(0xFF93C5FD);

  // Text
  static const Color textHeading = Color(0xFF163B65);
  static const Color textBody = Color(0xFF172B4D);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textDisabled = Color(0xFF94A3B8);

  // Lines
  static const Color border = Color(0xFFE2E8F0);
  static const Color borderInput = Color(0xFFCBD5E1);
  static const Color divider = Color(0xFFF1F5F9);

  // Feedback (accessible text shades; AA on their tinted backgrounds)
  static const Color success = Color(0xFF047857);
  static const Color successBg = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFFFBEB);
  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerBg = Color(0xFFFEF2F2);
  static const Color dangerBorder = Color(0xFFFCA5A5);
  // Chip outlines in each tone (AreaDeltaChip, decision AN).
  static const Color successBorder = Color(0xFFA7F3D0);
  static const Color warningBorder = Color(0xFFFDE68A);
  static const Color primaryBorder = Color(0xFFBFDBFE);

  // Tissue (always shown next to a text label; see inventory §2b)
  // Hue matches the Space's tissue map (pure red / yellow / black), not its
  // 40% mix, which is too pale on white (decision AO).
  static const Color tissueGranulation = Color(0xFFDC2626);
  static const Color tissueSlough = Color(0xFFFACC15);
  static const Color tissueNecrotic = Color(0xFF1E293B);
  // Thin darker outlines on swatches and bar segments, so the yellow stays
  // visible on white: slough fill is 1.5:1 on white, its edge 4.9:1.
  static const Color tissueGranulationEdge = Color(0xFF991B1B);
  static const Color tissueSloughEdge = Color(0xFFA16207);
  static const Color tissueNecroticEdge = Color(0xFF0F172A);

  // Comparison overlay: two neutral colours (no green / red verdict), the
  // overlap striped in their mix (decision AO, C3).
  static const Color compareEarlier = Color(0xFF2563EB); // primary
  static const Color compareLater = Color(0xFF64748B); // slate
  static const Color compareBoth = Color(0xFF446BBB); // mix of the two

  // Modal barrier: #0F172A at 45%
  static const Color scrimBase = Color(0xFF0F172A);
  static const Color scrim = Color(0x730F172A);

  // Charts
  static const Color chartGrid = Color(0xFFE8EDFF);
  // Flat fill under solid chart runs: primary (#2563EB) at 8% (decision AN).
  static const Color chartFill = Color(0x142563EB);

  // Measurement drawing on the reference-object screen. Deliberately NOT brand
  // colours: high contrast on skin (decision 14). Same values as before the
  // redesign (Colors.yellowAccent / Colors.redAccent).
  static const Color measureLine = Color(0xFFFFFF00);
  static const Color measurePoint = Color(0xFFFF5252);

  static const Color transparent = Color(0x00000000);
}
