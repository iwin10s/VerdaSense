import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radii.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Builds the app's [ThemeData]. Light only (decision 25).
///
/// GEOMETRY RULE (component_inventory.md §7): this theme must not change the
/// app bar height or button heights of ReferenceObjectScreen and
/// BoundingBoxScreen. Therefore it deliberately does NOT set:
///   - appBarTheme.toolbarHeight (AppTopBar sets its own 64px height),
///   - visualDensity, materialTapTargetSize or iconButtonTheme,
///   - any button minimumSize taller than 48 or any fixedSize.
/// test/theme/geometry_guard_test.dart enforces this.
abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,

      // Primary: actions and active state
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.surfaceSelected,
      onPrimaryContainer: AppColors.primaryPressed,

      // Secondary: navy heading tone on subtle fills (chips, segmented
      // buttons and other M3 widgets that fall back on secondary roles).
      secondary: AppColors.textHeading,
      onSecondary: AppColors.onPrimary,
      secondaryContainer: AppColors.surfaceSubtle,
      onSecondaryContainer: AppColors.textHeading,

      // Tertiary: the emerald "good" family
      tertiary: AppColors.success,
      onTertiary: AppColors.onPrimary,
      tertiaryContainer: AppColors.successBg,
      onTertiaryContainer: AppColors.success,

      // Error: danger family
      error: AppColors.danger,
      onError: AppColors.onPrimary,
      errorContainer: AppColors.dangerBg,
      onErrorContainer: AppColors.danger,

      // Surfaces. Every container role is white except the highest, so menus,
      // date pickers, dialogs and sheets never pick up M3 tonal tints.
      surface: AppColors.surface,
      onSurface: AppColors.textBody,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceDim: AppColors.divider,
      surfaceBright: AppColors.surface,
      surfaceContainerLowest: AppColors.surface,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surface,
      // Used by M3 for filled fields, inactive switch tracks, segmented tracks.
      surfaceContainerHighest: AppColors.surfaceSubtle,
      surfaceTint: AppColors.transparent,

      outline: AppColors.borderInput,
      outlineVariant: AppColors.border,

      // Flat design: shadows are never drawn, but the role must be defined.
      shadow: AppColors.scrimBase,
      scrim: AppColors.scrimBase,

      inverseSurface: AppColors.textBody,
      onInverseSurface: AppColors.onPrimary,
      inversePrimary: AppColors.primaryOnDark,

      // Deliberately left to default: primaryFixed / secondaryFixed /
      // tertiaryFixed (+ Dim and on* variants). They fall back to the
      // primary / secondary / tertiary roles set above, which are on-palette.
    );

    final textTheme = TextTheme(
      displaySmall: AppTypography.headlineLg.copyWith(color: AppColors.textHeading),
      headlineSmall: AppTypography.headlineMd.copyWith(color: AppColors.textHeading),
      titleLarge: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
      titleMedium: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
      bodyLarge: AppTypography.bodyLg.copyWith(color: AppColors.textBody),
      bodyMedium: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
      bodySmall: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
      labelLarge: AppTypography.button.copyWith(color: AppColors.textBody),
      labelMedium: AppTypography.labelMd.copyWith(color: AppColors.textBody),
      labelSmall: AppTypography.labelSm.copyWith(color: AppColors.textSecondary),
    );

    const lgShape = RoundedRectangleBorder(borderRadius: AppRadii.lgAll);
    const sheetShape = RoundedRectangleBorder(borderRadius: AppRadii.sheetAll);
    // ≤ 48 high: must not exceed the fixed button heights in §7 screens.
    const buttonMinSize = Size(64, 44);
    const buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.buttonPaddingH);

    OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadii.lgAll,
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AppTypography.fontFamily,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: AppColors.canvas,
      canvasColor: AppColors.surface,
      dividerColor: AppColors.divider,
      splashFactory: InkRipple.splashFactory,

      appBarTheme: AppBarTheme(
        // NO toolbarHeight here (see class doc).
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textHeading,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
        iconTheme: const IconThemeData(color: AppColors.textHeading),
        actionsIconTheme: const IconThemeData(color: AppColors.textHeading),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.textDisabled,
          elevation: 0,
          shadowColor: AppColors.transparent,
          surfaceTintColor: AppColors.transparent,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: lgShape,
          textStyle: AppTypography.button,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.border,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: lgShape,
          textStyle: AppTypography.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.textDisabled,
          side: const BorderSide(color: AppColors.borderInput),
          minimumSize: buttonMinSize,
          padding: buttonPadding,
          shape: lgShape,
          textStyle: AppTypography.button,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.textDisabled,
          shape: lgShape,
          textStyle: AppTypography.button,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
        floatingLabelStyle: AppTypography.labelMd.copyWith(color: AppColors.primary),
        hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.textDisabled),
        helperStyle: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
        errorStyle: AppTypography.bodySm.copyWith(color: AppColors.danger),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        border: inputBorder(AppColors.borderInput),
        enabledBorder: inputBorder(AppColors.borderInput),
        focusedBorder: inputBorder(AppColors.primary, 1.5),
        errorBorder: inputBorder(AppColors.danger),
        focusedErrorBorder: inputBorder(AppColors.danger, 1.5),
        disabledBorder: inputBorder(AppColors.border),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textBody,
        contentTextStyle: AppTypography.bodySm.copyWith(color: AppColors.onPrimary),
        actionTextColor: AppColors.primaryOnDark,
        elevation: 0,
        shape: lgShape,
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return AppColors.textDisabled;
          return states.contains(WidgetState.selected)
              ? AppColors.onPrimary
              : AppColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return AppColors.divider;
          return states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.border;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.transparent
                : AppColors.borderInput),
        // State is not shown by colour alone: a check icon when on.
        thumbIcon: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? const Icon(Icons.check, size: 16, color: AppColors.primary)
                : null),
      ),

      checkboxTheme: CheckboxThemeData(
        shape: const RoundedRectangleBorder(borderRadius: AppRadii.smAll),
        side: const BorderSide(color: AppColors.borderInput, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.transparent),
        checkColor: const WidgetStatePropertyAll(AppColors.onPrimary),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.sheetAll,
          side: BorderSide(color: AppColors.border),
        ),
        barrierColor: AppColors.scrim,
        titleTextStyle: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
        contentTextStyle: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        modalBackgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        modalElevation: 0,
        modalBarrierColor: AppColors.scrim,
        dragHandleColor: AppColors.border,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.sheetTop,
          side: BorderSide(color: AppColors.border),
        ),
      ),

      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        shape: sheetShape,
        headerBackgroundColor: AppColors.surface,
        headerForegroundColor: AppColors.textHeading,
        headerHeadlineStyle: AppTypography.headlineMd.copyWith(color: AppColors.textHeading),
        headerHelpStyle: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
        weekdayStyle: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
        dayStyle: AppTypography.bodySm,
        yearStyle: AppTypography.bodyMd,
        dividerColor: AppColors.divider,
        todayForegroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.primary),
        todayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : AppColors.transparent),
        todayBorder: const BorderSide(color: AppColors.primary),
        dayForegroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return AppColors.textDisabled;
          return states.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.textBody;
        }),
        dayBackgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : AppColors.transparent),
        yearForegroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.textBody),
        yearBackgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : AppColors.transparent),
        rangePickerBackgroundColor: AppColors.surface,
        rangePickerSurfaceTintColor: AppColors.transparent,
        confirmButtonStyle: TextButton.styleFrom(foregroundColor: AppColors.primary),
        cancelButtonStyle: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
      ),

      timePickerTheme: const TimePickerThemeData(
        backgroundColor: AppColors.surface,
        elevation: 0,
        shape: sheetShape,
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadii.lgAll,
          side: BorderSide(color: AppColors.border),
        ),
        textStyle: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
      ),

      cardTheme: const CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: AppColors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.lgAll,
          side: BorderSide(color: AppColors.border),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),

      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.surfaceSubtle,
        circularTrackColor: AppColors.transparent,
      ),

      listTileTheme: ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textBody,
        titleTextStyle: AppTypography.bodyLg.copyWith(color: AppColors.textBody),
        subtitleTextStyle: AppTypography.bodySm.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}
