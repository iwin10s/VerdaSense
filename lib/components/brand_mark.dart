import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Layout of the [BrandMark] (component_inventory.md C8).
enum BrandMarkLayout {
  /// Logo 64 above "VerdaSense" and an optional overline tagline (Sign in).
  stacked,

  /// Logo 36 beside "VerdaSense", no tagline (top bar).
  inline,
}

/// The VerdaSense logo and name (C8). Reads as "VerdaSense" to screen
/// readers. The asset file name is not user-facing.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.layout = BrandMarkLayout.stacked,
    this.tagline,
  });

  final BrandMarkLayout layout;

  /// Stacked layout only, shown as an uppercase overline.
  final String? tagline;

  /// App name (CLAUDE.md: all user-facing text says VerdaSense).
  static const String appName = 'VerdaSense';
  static const String _logoAsset = 'assets/icon/healingVision_icon.png';

  @override
  Widget build(BuildContext context) {
    final stacked = layout == BrandMarkLayout.stacked;
    final double logoSize = stacked ? 64 : 36;

    final logo = ClipRRect(
      borderRadius: stacked ? AppRadii.fullAll : AppRadii.lgAll,
      child: Image.asset(
        _logoAsset,
        width: logoSize,
        height: logoSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => SizedBox.square(dimension: logoSize),
      ),
    );

    final Widget mark = stacked
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              logo,
              const SizedBox(height: AppSpacing.sm),
              Text(
                appName,
                textAlign: TextAlign.center,
                style: AppTypography.headlineMd.copyWith(
                  color: AppColors.textHeading,
                ),
              ),
              if (tagline != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  tagline!.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              logo,
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  appName,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMd.copyWith(
                    color: AppColors.textHeading,
                  ),
                ),
              ),
            ],
          );

    return Semantics(
      label: appName,
      container: true,
      excludeSemantics: true,
      child: mark,
    );
  }
}
