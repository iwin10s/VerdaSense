import 'package:flutter/material.dart';

import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Kind of an [AppTextField] (component_inventory.md C5).
enum AppTextFieldKind {
  text,

  /// Starts hidden, with a show/hide toggle.
  password,
}

/// Text input with its label above the field (C5).
///
/// - Errors (from [errorText] or [validator]) show as a red border plus an
///   error icon and text below the field, never colour alone.
/// - Owns only ephemeral UI state: whether a password is visible.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.kind = AppTextFieldKind.text,
    this.hint,
    this.helperText,
    this.errorText,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.enabled = true,
    this.readOnly = false,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.prefix,
    this.suffix,
    this.labelTrailing,
    this.minLines,
    this.maxLines = 1,
    this.maxLength,
  }) : assert(kind != AppTextFieldKind.password || maxLines == 1, 'Passwords are single-line');

  final TextEditingController controller;
  final String label;
  final AppTextFieldKind kind;
  final String? hint;
  final String? helperText;

  /// Error from the screen / BLoC (e.g. "Incorrect email or password").
  final String? errorText;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final bool readOnly;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;

  /// Leading icon inside the field.
  final Widget? prefix;

  /// Trailing widget inside the field. Ignored for passwords (eye toggle).
  final Widget? suffix;

  /// Widget on the right of the label row, e.g. a "Forgot password?" link.
  final Widget? labelTrailing;

  /// Multi-line input (e.g. notes): set [minLines] and [maxLines] > 1.
  /// Defaults to a single line.
  final int? minLines;
  final int? maxLines;

  /// Character limit, shown as a counter under the field.
  final int? maxLength;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _obscured = true;

  bool get _isPassword => widget.kind == AppTextFieldKind.password;

  @override
  Widget build(BuildContext context) {
    final Widget? suffix = _isPassword
        ? IconButton(
            onPressed: () => setState(() => _obscured = !_obscured),
            // Label on the icon (not a tooltip) so screen readers read it as
            // the button's name.
            icon: Icon(
              _obscured
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: AppColors.textSecondary,
              semanticLabel: _obscured ? 'Show password' : 'Hide password',
            ),
          )
        : widget.suffix;

    final field = TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      obscureText: _isPassword && _obscured,
      enableSuggestions: !_isPassword,
      autocorrect: !_isPassword,
      keyboardType:
          widget.keyboardType ??
          (_isPassword ? TextInputType.visiblePassword : TextInputType.text),
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      autofillHints: widget.autofillHints,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      onTap: widget.onTap,
      validator: widget.validator,
      forceErrorText: widget.errorText,
      errorBuilder: (context, errorText) => _ErrorRow(errorText),
      style: AppTypography.bodyMd.copyWith(
        color: widget.enabled ? AppColors.textBody : AppColors.textDisabled,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        helperText: widget.helperText,
        helperMaxLines: 4,
        prefixIcon: widget.prefix,
        suffixIcon: suffix,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Wrap, not Row: at large text sizes the trailing link (e.g.
        // "Forgot password?") moves under the label instead of overflowing.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ExcludeSemantics(
              child: Text(
                widget.label,
                style: AppTypography.labelMd.copyWith(
                  color: AppColors.textBody,
                ),
              ),
            ),
            if (widget.labelTrailing != null) widget.labelTrailing!,
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        // The visible label above is excluded; the field itself carries it.
        Semantics(label: widget.label, child: field),
      ],
    );
  }
}

class _ErrorRow extends StatelessWidget {
  const _ErrorRow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.error_outline, size: 16, color: AppColors.danger),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: AppTypography.bodySm.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    ),
  );
}
