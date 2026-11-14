import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/auth_validation.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/auth/blocs/sign_up_bloc/sign_up_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_up_screen.dart';
import 'package:verdasense/screens/auth/widgets/forgot_password_sheet.dart';
import 'package:verdasense/screens/home/views/app_shell.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Sign in (Stitch: Sign in — Mobile; component_inventory.md §6 Auth).
///
/// [showConfirmEmailBanner] and [initialEmail] are passed only by Create
/// account after a successful sign-up: the banner asks the user to confirm
/// their email (it is announced to screen readers) and the email field is
/// pre-filled.
class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    this.showConfirmEmailBanner = false,
    this.initialEmail,
  });

  final bool showConfirmEmailBanner;
  final String? initialEmail;

  static const String confirmEmailMessage =
      'Check your email (and spam folder) to confirm your account, then sign in.';
  static const String failureMessage =
      "Couldn't sign in. Check your email and password, and confirm your email if your account is new.";
  static const String resetSentMessage =
      "If an account uses that email, we've sent a reset link.";

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail ?? '');
  final TextEditingController _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  /// True only while this screen's own sign-in request runs. The reset sheet
  /// also makes SignInBloc emit SignInProcess, which must not spin this button.
  bool _signingIn = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.showConfirmEmailBanner) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        SemanticsService.sendAnnouncement(
          View.of(context),
          SignInScreen.confirmEmailMessage,
          Directionality.of(context),
        );
      });
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_signingIn || !_formKey.currentState!.validate()) return;
    setState(() {
      _signingIn = true;
      _failed = false;
    });
    context.read<SignInBloc>().add(SignInRequired(_email.text, _password.text));
  }

  void _clearFailure(String _) {
    if (_failed) setState(() => _failed = false);
  }

  Future<void> _openForgotPassword() async {
    final sent = await ForgotPasswordSheet.show(
      context,
      initialEmail: _email.text.trim(),
    );
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(SignInScreen.resetSentMessage)),
      );
    }
  }

  void _openCreateAccount() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => BlocProvider(
          create: (context) => SignUpBloc(
            context.read<AuthenticationBloc>().userRepository,
          ),
          child: const SignUpScreen(),
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          // Smooth fade transition
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 300),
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
          BlocListener<SignInBloc, SignInState>(
            listenWhen: (_, state) =>
                _signingIn && (state is SignInSuccess || state is SignInFailure),
            listener: (context, state) {
              if (state is SignInSuccess) {
                // Lets iOS offer to save the password (only on success).
                TextInput.finishAutofillContext();
                setState(() => _signingIn = false);
              } else {
                setState(() {
                  _signingIn = false;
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
                    const BrandMark(tagline: 'Wound Care Monitoring'),
                    const SizedBox(height: AppSpacing.xl),
                    if (widget.showConfirmEmailBanner) ...[
                      const InfoBanner(
                        tone: InfoBannerTone.success,
                        message: SignInScreen.confirmEmailMessage,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    AppCard(
                      padding: AppCardPadding.lg,
                      child: Form(
                        key: _formKey,
                        child: AutofillGroup(
                          onDisposeAction: AutofillContextAction.cancel,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  'Sign in',
                                  style: AppTypography.headlineMd
                                      .copyWith(color: AppColors.textHeading),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Track your wound healing.',
                                style: AppTypography.bodyMd
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: AppSpacing.lg),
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
                                onChanged: _clearFailure,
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
                                hint: 'Enter your password',
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                errorText: _failed ? SignInScreen.failureMessage : null,
                                onChanged: _clearFailure,
                                onSubmitted: (_) => _submit(),
                                validator: (value) => (value ?? '').isEmpty
                                    ? 'Enter your password'
                                    : null,
                                labelTrailing: AppButton(
                                  label: 'Forgot password?',
                                  variant: AppButtonVariant.text,
                                  size: AppButtonSize.compact,
                                  expand: false,
                                  onPressed: _openForgotPassword,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AppButton(
                                label: 'Sign in',
                                isLoading: _signingIn,
                                onPressed: _submit,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'New here?',
                                    style: AppTypography.bodyMd
                                        .copyWith(color: AppColors.textSecondary),
                                  ),
                                  AppButton(
                                    label: 'Create account',
                                    variant: AppButtonVariant.text,
                                    size: AppButtonSize.compact,
                                    expand: false,
                                    onPressed: _openCreateAccount,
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
