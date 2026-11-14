import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Opens [builder] (usually an [AppSheet]) as a modal bottom sheet that can
/// grow up to the screen height and rise with the keyboard.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
  );
}

/// Body of a modal bottom sheet (component_inventory.md C12).
///
/// Keyboard-safe: the sheet is padded by the keyboard inset, and title,
/// content and actions share one scroll view limited to the space above the
/// keyboard. On small phones it scrolls instead of overflowing, and a
/// focused field scrolls into view. Actions are stacked full width, primary
/// on top, and scroll with the content.
class AppSheet extends StatelessWidget {
  const AppSheet({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.primaryAction,
    this.secondaryAction,
    this.showHandle = true,
    this.scrollController,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// Usually a primary [AppButton].
  final Widget? primaryAction;

  /// Usually a text [AppButton] such as "Cancel". Shown below [primaryAction].
  final Widget? secondaryAction;
  final bool showHandle;

  /// For use inside a `DraggableScrollableSheet`.
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The route's safe area covers the top only; add the bottom inset unless
    // the keyboard already covers it.
    final bottomSafe = keyboard > 0 ? 0.0 : MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          showHandle ? AppSpacing.smd : AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl + bottomSafe,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showHandle) ...[
              const Center(
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: 40,
                    height: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: AppRadii.fullAll,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle!,
                style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            child,
            if (primaryAction != null || secondaryAction != null)
              const SizedBox(height: AppSpacing.lg),
            if (primaryAction != null) primaryAction!,
            if (primaryAction != null && secondaryAction != null)
              const SizedBox(height: AppSpacing.sm),
            if (secondaryAction != null) secondaryAction!,
          ],
        ),
      ),
    );
  }
}
