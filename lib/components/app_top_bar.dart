import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:verdasense/components/brand_mark.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Which top bar an [AppTopBar] is (component_inventory.md C9).
enum AppTopBarVariant {
  /// Logo + "VerdaSense". Home only.
  brand,

  /// Tab-root title (`headlineSm`), no logo.
  title,

  /// Back button + title (`titleMd`) + optional subtitle.
  detail,
}

/// The app's top bar (C9): 64px, white, 1px bottom border, flat.
///
/// Not for ReferenceObjectScreen / BoundingBoxScreen: they keep `MyAppBar`
/// at 57px because its height feeds the measurement geometry (§7).
///
/// Text scaling inside the bar is capped at [maxTextScale], because a
/// [PreferredSizeWidget]'s height can't follow text scale. Titles are one
/// line with ellipsis; the full title stays in semantics.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar.brand({super.key, this.actions = const []})
    : variant = AppTopBarVariant.brand,
      title = null,
      subtitle = null,
      onBack = null;

  const AppTopBar.title({
    super.key,
    required String this.title,
    this.actions = const [],
  }) : variant = AppTopBarVariant.title,
       subtitle = null,
       onBack = null;

  const AppTopBar.detail({
    super.key,
    required String this.title,
    this.subtitle,
    this.onBack,
    this.actions = const [],
  }) : variant = AppTopBarVariant.detail;

  final AppTopBarVariant variant;
  final String? title;

  /// Detail only, e.g. "14 Oct 2026, 10:30 AM". Null hides the line.
  final String? subtitle;

  /// Detail only. Null → `Navigator.maybePop`.
  final VoidCallback? onBack;

  /// Trailing widgets, e.g. a compact tonal [AppButton] or an avatar.
  final List<Widget> actions;

  static const double height = 64;
  static const double maxTextScale = 1.3;
  static const String backLabel = 'Back';

  @override
  Size get preferredSize => const Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final isDetail = variant == AppTopBarVariant.detail;

    final Widget leading = switch (variant) {
      AppTopBarVariant.brand => const BrandMark(layout: BrandMarkLayout.inline),
      AppTopBarVariant.title => Semantics(
        header: true,
        child: Text(
          title!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
        ),
      ),
      AppTopBarVariant.detail => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
            ),
        ],
      ),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Material(
        color: AppColors.surface,
        child: SafeArea(
          bottom: false,
          child: Container(
            height: height,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            // The back button's 48px box has its icon 12px in, so the icon
            // lines up with the page margin.
            padding: EdgeInsets.only(
              left: isDetail ? AppSpacing.pageMargin - 12 : AppSpacing.pageMargin,
              right: AppSpacing.pageMargin,
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: maxTextScale,
              child: Row(
                children: [
                  if (isDetail) ...[
                    IconButton(
                      onPressed: onBack ?? () => Navigator.maybePop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: AppSpacing.minTouchTarget,
                        height: AppSpacing.minTouchTarget,
                      ),
                      icon: const Icon(
                        Icons.arrow_back,
                        color: AppColors.textHeading,
                        semanticLabel: backLabel,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Expanded(
                    child: Align(alignment: Alignment.centerLeft, child: leading),
                  ),
                  for (final action in actions) ...[
                    const SizedBox(width: AppSpacing.sm),
                    action,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
