import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:user_repository/user_repository.dart';

import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/auth_validation.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/auth/blocs/sign_up_bloc/sign_up_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/auth/widgets/password_rule_checklist.dart';
import 'package:verdasense/screens/home/views/app_shell.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Create account (Stitch: Create Account; component_inventory.md §6 Auth).
///
/// Email confirmation is on: a successful sign-up has no session, so this
/// screen returns to Sign in (with the confirm-email banner and the email
/// pre-filled) instead of entering the app.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  static const String failureMessage =
      "Couldn't create your account. Check your connection and try again.";

  static const List<String> terms = [
    'VerdaSense supports your care. It does not diagnose wounds.',
    'A healthcare professional must check your results.',
    'The AI can outline a wound or its tissue incorrectly.',
    'Your photos and results may be used to retrain the AI and improve its accuracy.',
  ];

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  PasswordRules _rules = passwordRules('');
  bool _signingUp = false;
  bool _failed = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _submit() {
    if (_signingUp || !_formKey.currentState!.validate()) return;
    _showTermsDialog();
  }

  Future<void> _showTermsDialog() {
    var accepted = false;
    return showAppDialog<void>(
      context: context,
      barrierDismissible: false, // User must interact with the dialog
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AppDialog(
          title: 'Terms & Medical Disclaimer',
          message: 'Read and accept these terms to continue.',
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final term in SignUpScreen.terms)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    '• $term',
                    style: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
                  ),
                ),
              CheckboxListTile(
                value: accepted,
                onChanged: (value) => setDialogState(() => accepted = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'I accept the Terms of Use and Medical Disclaimer',
                  style: AppTypography.bodyMd.copyWith(color: AppColors.textBody),
                ),
              ),
            ],
          ),
          primaryAction: AppButton(
            label: 'Accept and create account',
            onPressed: accepted
                ? () {
                    Navigator.of(dialogContext).pop();
                    _executeSignUp();
                  }
                : null, // Disabled until the box is ticked
          ),
          secondaryAction: AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    );
  }

  void _executeSignUp() {
    // A new MyUser, not MyUser.empty: mutating the shared empty instance
    // would leak this sign-up's email and name into it.
    final myUser = MyUser(userId: '', email: _email.text, name: _name.text);
    setState(() => _failed = false);
    context.read<SignUpBloc>().add(SignUpRequired(myUser, _password.text));
  }

  void _openSignIn({bool afterSignUp = false}) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => BlocProvider(
          create: (context) => SignInBloc(
            context.read<AuthenticationBloc>().userRepository,
          ),
          child: afterSignUp
              ? SignInScreen(showConfirmEmailBanner: true, initialEmail: _email.text)
              : const SignInScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MultiBlocListener(
        listeners: [
          BlocListener<AuthenticationBloc, AuthenticationState>(
            listener: (context, state) {
              if (state.status == AuthenticationStatus.authenticated) {
                // Replace the entire stack with AppShell for persistent nav
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const AppShell()),
                  (route) => false,
                );
              }
            },
          ),
          BlocListener<SignUpBloc, SignUpState>(
            listener: (context, state) {
              if (state is SignUpProcess) {
                setState(() => _signingUp = true);
              } else if (state is SignUpSuccess) {
                setState(() => _signingUp = false);
                // Lets iOS offer to save the new password (only on success).
                TextInput.finishAutofillContext();
                // Email confirmation is on: there's no session yet, so go
                // back to Sign in instead of entering the app.
                _openSignIn(afterSignUp: true);
              } else if (state is SignUpFailure) {
                setState(() {
                  _signingUp = false;
                  _failed = true;
                });
              }
            },
          ),
        ],
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSpacing.maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.md),
                    Semantics(
                      header: true,
                      child: Text(
                        'Create account',
                        style: AppTypography.headlineMd
                            .copyWith(color: AppColors.textHeading),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Create an account to track your wound healing.',
                      style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    AppCard(
                      padding: AppCardPadding.lg,
                      child: Form(
                        key: _formKey,
                        child: AutofillGroup(
                          onDisposeAction: AutofillContextAction.cancel,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppTextField(
                                controller: _name,
                                label: 'Full name',
                                hint: 'Your full name',
                                keyboardType: TextInputType.name,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                validator: (value) {
                                  final v = value ?? '';
                                  if (v.isEmpty) return 'Enter your name';
                                  if (v.length > 30) return 'Use 30 characters or fewer';
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _email,
                                label: 'Email',
                                hint: 'name@example.com',
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.email,
                                  AutofillHints.username,
                                ],
                                validator: (value) {
                                  final v = value ?? '';
                                  if (v.isEmpty) return 'Enter your email';
                                  if (!isValidEmail(v)) {
                                    return 'Enter an email like name@example.com';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _password,
                                label: 'Password',
                                kind: AppTextFieldKind.password,
                                hint: 'Create a password',
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.newPassword],
                                onChanged: (value) =>
                                    setState(() => _rules = passwordRules(value)),
                                validator: (value) {
                                  final v = value ?? '';
                                  if (v.isEmpty) return 'Create a password';
                                  if (!passwordRules(v).allMet) {
                                    return "Your password doesn't meet all the rules";
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              PasswordRuleChecklist(rules: _rules),
                              const SizedBox(height: AppSpacing.md),
                              AppTextField(
                                controller: _confirm,
                                label: 'Confirm password',
                                kind: AppTextFieldKind.password,
                                hint: 'Re-enter your password',
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.newPassword],
                                onSubmitted: (_) => _submit(),
                                validator: (value) {
                                  final v = value ?? '';
                                  if (v.isEmpty) return 'Re-enter your password';
                                  if (v != _password.text) return "Passwords don't match";
                                  return null;
                                },
                              ),
                              if (_failed) ...[
                                const SizedBox(height: AppSpacing.md),
                                const InfoBanner(
                                  tone: InfoBannerTone.danger,
                                  message: SignUpScreen.failureMessage,
                                ),
                              ],
                              const SizedBox(height: AppSpacing.lg),
                              AppButton(
                                label: 'Create account',
                                isLoading: _signingUp,
                                trailing: const Icon(Icons.arrow_forward),
                                onPressed: _submit,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Already have an account?',
                                    style: AppTypography.bodyMd
                                        .copyWith(color: AppColors.textSecondary),
                                  ),
                                  AppButton(
                                    label: 'Sign in',
                                    variant: AppButtonVariant.text,
                                    size: AppButtonSize.compact,
                                    expand: false,
                                    onPressed: _openSignIn,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
