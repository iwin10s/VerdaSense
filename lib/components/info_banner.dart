import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Tone of an [InfoBanner] (component_inventory.md C7).
enum InfoBannerTone { info, neutral, warning, success, danger }

/// [banner]: tinted box. [caption]: centred icon + grey text, no fill.
enum InfoBannerLayout { banner, caption }

/// A short informational message with an icon (C7).
///
/// [title] is a bold lead-in in the same paragraph ("**Emergency?** Go…").
/// Every tone has its own icon, so tone is never shown by colour alone.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.message,
    this.tone = InfoBannerTone.info,
    this.layout = InfoBannerLayout.banner,
    this.title,
    this.icon,
    this.trailing,
  });

  final String message;
  final InfoBannerTone tone;
  final InfoBannerLayout layout;
  final String? title;
  final IconData? icon;

  /// Banner layout only, e.g. a compact AppButton.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color iconColor, IconData defaultIcon) = switch (tone) {
      InfoBannerTone.info => (
        AppColors.surfaceSelected,
        AppColors.primary,
        Icons.info,
      ),
      InfoBannerTone.neutral => (
        AppColors.surfaceSubtle,
        AppColors.textSecondary,
        Icons.info_outline,
      ),
      InfoBannerTone.warning => (
        AppColors.warningBg,
        AppColors.warning,
        Icons.warning_amber,
      ),
      InfoBannerTone.success => (
        AppColors.successBg,
        AppColors.success,
        Icons.check_circle,
      ),
      InfoBannerTone.danger => (
        AppColors.dangerBg,
        AppColors.danger,
        Icons.error_outline,
      ),
    };

    final isCaption = layout == InfoBannerLayout.caption;
    final textColor = isCaption ? AppColors.textSecondary : AppColors.textBody;
    final text = Text.rich(
      TextSpan(
        style: AppTypography.bodySm.copyWith(color: textColor),
        children: [
          if (title != null)
            TextSpan(
              text: '$title ',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          TextSpan(text: message),
        ],
      ),
      textAlign: isCaption ? TextAlign.center : TextAlign.start,
    );

    if (isCaption) {
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon ?? defaultIcon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: AppSpacing.xs),
            Flexible(child: text),
          ],
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: AppRadii.lgAll),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon ?? defaultIcon, size: 20, color: iconColor),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: trailing == null
                  ? text
                  // Wrap: the trailing widget sits beside the text when it
                  // fits and drops below it at large text sizes.
                  : Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [text, trailing!],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
