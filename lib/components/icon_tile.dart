import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';

/// Size of an [IconTile]: 28 / 40 / 48 / 64 (component_inventory.md C4).
enum IconTileSize { sm, md, lg, xl }

/// Colour tone of an [IconTile].
enum IconTileTone { primary, neutral, success, warning, danger }

/// Tinted rounded square holding an icon (C4).
///
/// Fixed size: it does not grow with text scale. Decorative unless
/// [semanticLabel] is given; its meaning must come from the text beside it,
/// so the tone is never the only signal.
class IconTile extends StatelessWidget {
  const IconTile({
    super.key,
    required this.icon,
    this.size = IconTileSize.md,
    this.tone = IconTileTone.primary,
    this.semanticLabel,
  });

  final IconData icon;
  final IconTileSize size;
  final IconTileTone tone;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final (double box, double iconSize, BorderRadius radius) = switch (size) {
      IconTileSize.sm => (28, 16, AppRadii.mdAll),
      IconTileSize.md => (40, 22, AppRadii.lgAll),
      IconTileSize.lg => (48, 26, AppRadii.lgAll),
      IconTileSize.xl => (64, 32, AppRadii.lgAll),
    };

    final (Color fill, Color iconColor) = switch (tone) {
      IconTileTone.primary => (AppColors.surfaceSelected, AppColors.primary),
      IconTileTone.neutral => (
        AppColors.surfaceSubtle,
        AppColors.textSecondary,
      ),
      IconTileTone.success => (AppColors.successBg, AppColors.success),
      IconTileTone.warning => (AppColors.warningBg, AppColors.warning),
      IconTileTone.danger => (AppColors.dangerBg, AppColors.danger),
    };

    final tile = SizedBox.square(
      dimension: box,
      child: DecoratedBox(
        decoration: BoxDecoration(color: fill, borderRadius: radius),
        child: Center(
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );

    if (semanticLabel == null) return ExcludeSemantics(child: tile);
    return Semantics(
      label: semanticLabel,
      image: true,
      child: ExcludeSemantics(child: tile),
    );
  }
}
