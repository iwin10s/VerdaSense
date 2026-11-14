import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/auth_validation.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';

/// "Forgot password?" sheet on Sign in (Stitch: Reset Password).
///
/// Owns its email controller (pre-filled from Sign in) and disposes it.
/// Stays open with Send loading until [SignInBloc] answers: on
/// [PasswordResetSent] it pops with `true` (Sign in shows the SnackBar); on
/// [PasswordResetFailure] it shows an error under the field. Open it with
/// [show], which passes the screen's [SignInBloc] into the modal route.
class ForgotPasswordSheet extends StatefulWidget {
  const ForgotPasswordSheet({super.key, this.initialEmail = ''});

  final String initialEmail;

  static const String failureMessage =
      "Couldn't send the link. Check the email and your connection, then try again.";

  /// Opens the sheet. Returns `true` when the reset link was sent.
  static Future<bool?> show(BuildContext context, {String initialEmail = ''}) {
    final bloc = context.read<SignInBloc>();
    return showAppSheet<bool>(
      context: context,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: ForgotPasswordSheet(initialEmail: initialEmail),
      ),
    );
  }

  @override
  State<ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<ForgotPasswordSheet> {
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  final _formKey = GlobalKey<FormState>();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() {
    if (_sending || !_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    context.read<SignInBloc>().add(PasswordResetRequired(_email.text.trim()));
  }

  String? _validate(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email';
    if (!isValidEmail(v)) return 'Enter an email like name@example.com';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SignInBloc, SignInState>(
      // Only answers to this sheet's own request.
      listenWhen: (_, state) =>
          _sending && (state is PasswordResetSent || state is PasswordResetFailure),
      listener: (context, state) {
        if (state is PasswordResetSent) {
          Navigator.pop(context, true);
        } else {
          setState(() {
            _sending = false;
            _error = ForgotPasswordSheet.failureMessage;
          });
        }
      },
      child: Form(
        key: _formKey,
        child: AppSheet(
          title: 'Reset password',
          subtitle: "We'll email you a reset link.",
          primaryAction: AppButton(
            label: 'Send reset link',
            isLoading: _sending,
            onPressed: _send,
          ),
          secondaryAction: AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(context, false),
          ),
          child: AppTextField(
            controller: _email,
            label: 'Email',
            hint: 'name@example.com',
            helperText: 'Make sure you can open this inbox.',
            errorText: _error,
            validator: _validate,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.send,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _send(),
          ),
        ),
      ),
    );
  }
}
