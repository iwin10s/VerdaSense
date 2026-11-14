import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/auth_validation.dart';
import 'package:verdasense/screens/auth/blocs/reset_password_bloc.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Set a new password after the recovery deep link. Not in Stitch: same
/// layout as before, restyled with theme tokens and components
/// (component_inventory.md §1b, §6 Auth).
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});

  static const String successMessage = 'Password updated. Sign in with your new password.';
  static const String failureMessage =
      "Couldn't update your password. The link may have expired. Request a new one from Sign in.";

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      context.read<ResetPasswordBloc>().add(
            ResetPasswordRequired(passwordController.text.trim()),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar.title(title: 'New password'),
      body: BlocListener<ResetPasswordBloc, ResetPasswordState>(
        listener: (context, state) {
          if (state is ResetPasswordSuccess) {
            // Lets iOS update the saved password (only on success).
            TextInput.finishAutofillContext();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(ResetPasswordScreen.successMessage)),
            );
            // This screen can be the root route (password-recovery deep
            // link); maybePop does nothing there, and the sign-out that
            // follows the update shows Sign in.
            Navigator.maybePop(context);
          } else if (state is ResetPasswordFailure) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text(ResetPasswordScreen.failureMessage)),
            );
          }
        },
        // Scrolls so the fields stay reachable with the keyboard open or
        // large text; otherwise the same column as before.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Set a new password for your account.',
                    style: AppTypography.bodyLg.copyWith(color: AppColors.textBody),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppTextField(
                    controller: passwordController,
                    label: 'New password',
                    kind: AppTextFieldKind.password,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (value) {
                      final v = value ?? '';
                      if (v.isEmpty) return 'Create a password';
                      if (!passwordRules(v).allMet) {
                        return "Your password doesn't meet all the rules";
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: confirmPasswordController,
                    label: 'Confirm new password',
                    kind: AppTextFieldKind.password,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => _submit(),
                    validator: (value) {
                      final v = value ?? '';
                      if (v.isEmpty) return 'Re-enter your password';
                      if (v != passwordController.text) return "Passwords don't match";
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  BlocBuilder<ResetPasswordBloc, ResetPasswordState>(
                    builder: (context, state) => AppButton(
                      label: 'Update password',
                      isLoading: state is ResetPasswordProcess,
                      onPressed: _submit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
