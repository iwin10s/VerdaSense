import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Visual style of an [AppButton] (component_inventory.md C1).
enum AppButtonVariant {
  /// Filled primary. One per screen.
  primary,

  /// White with a border and primary text.
  secondary,

  /// Light blue fill, for low-emphasis actions on white cards.
  tonal,

  /// Text only.
  text,

  /// White with a red border and red text. The label must name the action.
  destructive,
}

/// Minimum height of an [AppButton]: 50 or 44. Buttons grow beyond it when
/// the label wraps or text is scaled. Compact keeps a 48px tap target.
enum AppButtonSize { regular, compact }

/// The app's only button (C1). Stateless; data in, callbacks out.
///
/// - [onPressed] null → disabled.
/// - [isLoading] → spinner instead of [leading], label stays visible, taps
///   ignored, read by screen readers as "<label>, loading".
/// - Labels wrap and never truncate.
/// - [expand] makes it full width; inside a Row use `expand: false` or wrap it
///   in Expanded.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.regular,
    this.isLoading = false,
    this.expand = true,
    this.leading,
    this.trailing,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool isLoading;
  final bool expand;
  final Widget? leading;
  final Widget? trailing;

  static const double _iconSize = 20;

  ({Color background, Color foreground, Color? border}) get _colors =>
      switch (variant) {
        AppButtonVariant.primary => (
          background: AppColors.primary,
          foreground: AppColors.onPrimary,
          border: null,
        ),
        AppButtonVariant.secondary => (
          background: AppColors.surface,
          foreground: AppColors.primary,
          border: AppColors.borderInput,
        ),
        AppButtonVariant.tonal => (
          background: AppColors.surfaceSelected,
          foreground: AppColors.primaryPressed,
          border: null,
        ),
        AppButtonVariant.text => (
          background: AppColors.transparent,
          foreground: AppColors.primary,
          border: null,
        ),
        AppButtonVariant.destructive => (
          background: AppColors.surface,
          foreground: AppColors.danger,
          border: AppColors.dangerBorder,
        ),
      };

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final minHeight = size == AppButtonSize.regular ? 50.0 : 44.0;
    // While loading the button keeps its enabled colours but ignores taps.
    final bool showDisabled = onPressed == null && !isLoading;

    final style = ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (showDisabled) {
          return variant == AppButtonVariant.text
              ? AppColors.transparent
              : AppColors.border;
        }
        if (variant == AppButtonVariant.primary &&
            states.contains(WidgetState.pressed)) {
          return AppColors.primaryPressed;
        }
        return colors.background;
      }),
      foregroundColor: WidgetStatePropertyAll(
        showDisabled ? AppColors.textDisabled : colors.foreground,
      ),
      iconColor: WidgetStatePropertyAll(
        showDisabled ? AppColors.textDisabled : colors.foreground,
      ),
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (variant == AppButtonVariant.primary) return AppColors.transparent;
        if (states.contains(WidgetState.pressed)) {
          return colors.foreground.withValues(alpha: 0.10);
        }
        return null;
      }),
      side: colors.border == null
          ? null
          : WidgetStatePropertyAll(
              BorderSide(
                color: showDisabled ? AppColors.border : colors.border!,
              ),
            ),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: AppRadii.lgAll),
      ),
      minimumSize: WidgetStatePropertyAll(Size(64, minHeight)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: AppSpacing.buttonPaddingH,
          vertical: AppSpacing.smd,
        ),
      ),
      textStyle: const WidgetStatePropertyAll(AppTypography.button),
      elevation: const WidgetStatePropertyAll(0),
      shadowColor: const WidgetStatePropertyAll(AppColors.transparent),
      surfaceTintColor: const WidgetStatePropertyAll(AppColors.transparent),
      tapTargetSize: MaterialTapTargetSize.padded,
      alignment: Alignment.center,
    );

    final Widget? lead = isLoading
        ? SizedBox.square(
            dimension: _iconSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: colors.foreground,
            ),
          )
        : leading;

    // Text.rich with WidgetSpans lets the label wrap with icons inline, works
    // with unbounded widths and inside IntrinsicWidth (e.g. dialog actions).
    final content = Text.rich(
      TextSpan(
        children: [
          if (lead != null) ...[
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: _icon(lead),
            ),
            const WidgetSpan(child: SizedBox(width: AppSpacing.sm)),
          ],
          TextSpan(text: label),
          if (trailing != null) ...[
            const WidgetSpan(child: SizedBox(width: AppSpacing.sm)),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: _icon(trailing!),
            ),
          ],
        ],
      ),
      textAlign: TextAlign.center,
      softWrap: true,
    );

    Widget button = TextButton(
      onPressed: isLoading ? null : onPressed,
      style: style,
      child: content,
    );

    if (isLoading) {
      button = Semantics(
        button: true,
        enabled: false,
        label: '$label, loading',
        excludeSemantics: true,
        child: button,
      );
    }

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }

  Widget _icon(Widget child) => IconTheme.merge(
    data: const IconThemeData(size: _iconSize),
    child: child,
  );
}
