import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/blocs/reset_password_bloc.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Change password (Profile → Security; inventory `ChangePasswordDialog`).
/// Needs a [ResetPasswordBloc] above it, which updates the password and then
/// signs out. It doesn't close itself on success: the sign-out makes
/// app_view close everything and show Sign in (decision AS).
class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  static const String title = 'Change password';
  static const String newLabel = 'New password';
  static const String confirmLabel = 'Confirm new password';
  static const String note = "You'll be signed out after changing your password.";
  static const String submitLabel = 'Change password';
  static const String cancelLabel = 'Cancel';
  static const String fillBoth = 'Enter the new password twice.';
  static const String tooShort = 'Use at least 8 characters.';
  static const String noMatch = "The passwords don't match.";
  static const String samePassword = 'Choose a password you haven\'t used before.';
  static const String failed = "Couldn't change your password. Try again.";

  /// Readable copy for a failure from the auth service (never raw text).
  static String failureCopy(String message) =>
      message.toLowerCase().contains('different from the old password') ? samePassword : failed;

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    final pw = _new.text.trim();
    final again = _confirm.text.trim();
    String? error;
    if (pw.isEmpty || again.isEmpty) {
      error = ChangePasswordDialog.fillBoth;
    } else if (pw.length < 8) {
      error = ChangePasswordDialog.tooShort;
    } else if (pw != again) {
      error = ChangePasswordDialog.noMatch;
    }
    setState(() => _error = error);
    if (error == null) context.read<ResetPasswordBloc>().add(ResetPasswordRequired(pw));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ResetPasswordBloc, ResetPasswordState>(
      builder: (context, state) {
        final busy = state is ResetPasswordProcess || state is ResetPasswordSuccess;
        final error = _error ?? (state is ResetPasswordFailure ? ChangePasswordDialog.failureCopy(state.message) : null);
        return AppDialog(
          title: ChangePasswordDialog.title,
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _new,
                label: ChangePasswordDialog.newLabel,
                kind: AppTextFieldKind.password,
                enabled: !busy,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _confirm,
                label: ChangePasswordDialog.confirmLabel,
                kind: AppTextFieldKind.password,
                enabled: !busy,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
              ),
              if (error != null) ...[
                const SizedBox(height: AppSpacing.smd),
                InfoBanner(tone: InfoBannerTone.danger, message: error),
              ],
              const SizedBox(height: AppSpacing.smd),
              Text(ChangePasswordDialog.note, style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          primaryAction: AppButton(
            label: ChangePasswordDialog.submitLabel,
            isLoading: busy,
            onPressed: busy ? null : _submit,
          ),
          secondaryAction: AppButton(
            label: ChangePasswordDialog.cancelLabel,
            variant: AppButtonVariant.text,
            onPressed: busy ? null : () => Navigator.of(context).pop(),
          ),
        );
      },
    );
  }
}
