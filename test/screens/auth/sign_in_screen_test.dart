import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/auth/widgets/forgot_password_sheet.dart';

import 'auth_test_harness.dart';

Widget _signIn(FakeUserRepository repo, {bool banner = false, String? email}) => BlocProvider(
      create: (_) => SignInBloc(repo),
      child: SignInScreen(showConfirmEmailBanner: banner, initialEmail: email),
    );

Future<void> _fill(WidgetTester tester, {String email = 'pat@example.com', String password = 'secret'}) async {
  await tester.enterText(fieldLabelled('Email'), email);
  await tester.enterText(fieldLabelled('Password'), password);
}

Future<void> _tapSignIn(WidgetTester tester) async {
  await tester.ensureVisible(buttonLabelled('Sign in'));
  await tester.tap(buttonLabelled('Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  group('Sign in', () {
    testWidgets('empty fields show both validator messages and send nothing', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      await _tapSignIn(tester);
      expect(find.text('Enter your email'), findsOneWidget);
      // The approved hint is also "Enter your password": hint + error.
      expect(find.text('Enter your password'), findsNWidgets(2));
      expect(repo.signInCalls, isEmpty);
    });

    testWidgets('an invalid email is rejected; any non-empty password is accepted', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      await _fill(tester, email: 'abc', password: 'x');
      await _tapSignIn(tester);
      expect(find.text('Enter an email like name@example.com'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget, reason: 'only the hint');
      expect(repo.signInCalls, isEmpty);

      // Decision 7.1: sign-in doesn't apply the sign-up strength rules.
      await tester.enterText(fieldLabelled('Email'), 'pat@example.com');
      await _tapSignIn(tester);
      expect(repo.signInCalls, [('pat@example.com', 'x')]);
    });

    testWidgets('failure shows the error under Password only; typing clears it', (tester) async {
      final repo = FakeUserRepository()..signInError = Exception('Invalid login credentials');
      await pumpAuth(tester, repo, _signIn(repo));
      await _fill(tester);
      await _tapSignIn(tester);

      expect(find.text(SignInScreen.failureMessage), findsOneWidget);
      final passwordField = find.widgetWithText(AppTextField, 'Password');
      expect(find.descendant(of: passwordField, matching: find.text(SignInScreen.failureMessage)),
          findsOneWidget);
      expect(find.textContaining('Invalid login credentials'), findsNothing,
          reason: 'raw exception text is never shown');
      expect(finishedAutofill(tester), isFalse, reason: 'nothing is saved on failure');
      expect(tester.widget<AppButton>(buttonLabelled('Sign in')).isLoading, isFalse);

      await tester.enterText(fieldLabelled('Email'), 'pat2@example.com');
      await tester.pump();
      expect(find.text(SignInScreen.failureMessage), findsNothing);

      // Again, cleared by editing the field that shows the error.
      await _tapSignIn(tester);
      expect(find.text(SignInScreen.failureMessage), findsOneWidget);
      await tester.enterText(fieldLabelled('Password'), 'secret2');
      await tester.pump();
      expect(find.text(SignInScreen.failureMessage), findsNothing);
    });

    testWidgets('success finishes the autofill context', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      await _fill(tester);
      await _tapSignIn(tester);
      expect(repo.signInCalls, hasLength(1));
      expect(finishedAutofill(tester), isTrue);
      expect(find.text(SignInScreen.failureMessage), findsNothing);
    });

    testWidgets('the confirm-email banner, pre-filled email and announcement after sign-up',
        (tester) async {
      final repo = FakeUserRepository();
      final announcements = recordAnnouncements(tester);
      await pumpAuth(tester, repo, _signIn(repo, banner: true, email: 'new@example.com'));
      await tester.pumpAndSettle();

      final banner = tester.widget<InfoBanner>(find.byType(InfoBanner));
      expect(banner.tone, InfoBannerTone.success);
      expect(banner.message,
          'Check your email (and spam folder) to confirm your account, then sign in.');
      expect(tester.widget<EditableText>(fieldLabelled('Email')).controller.text, 'new@example.com');
      expect(announcements, [SignInScreen.confirmEmailMessage]);
    });

    testWidgets('by default there is no banner, no announcement and an empty email', (tester) async {
      final repo = FakeUserRepository();
      final announcements = recordAnnouncements(tester);
      await pumpAuth(tester, repo, _signIn(repo));
      await tester.pumpAndSettle();
      expect(find.byType(InfoBanner), findsNothing);
      expect(announcements, isEmpty);
      expect(tester.widget<EditableText>(fieldLabelled('Email')).controller.text, isEmpty);
    });

    testWidgets('copy: VerdaSense, never HealingVision or "Hospital Email"; no privacy line',
        (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      expect(find.textContaining('VerdaSense'), findsOneWidget);
      expect(find.textContaining('HealingVision'), findsNothing);
      expect(find.textContaining('Hospital Email'), findsNothing);
      expect(find.textContaining('private and encrypted'), findsNothing);
      expect(find.text('Track your wound healing.'), findsOneWidget);
      expect(find.text('New here?'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('no overflow at 360px, text scale $scale (banner + error)', (tester) async {
        final repo = FakeUserRepository()..signInError = Exception('x');
        await pumpAuth(tester, repo, _signIn(repo, banner: true, email: 'pat@example.com'),
            width: 360, height: 780, textScale: scale);
        await tester.pumpAndSettle();
        await tester.enterText(fieldLabelled('Password'), 'secret');
        await _tapSignIn(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(SignInScreen.failureMessage), findsOneWidget);
      });
    }
  });

  group('Forgot password sheet', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.ensureVisible(buttonLabelled('Forgot password?'));
      await tester.tap(buttonLabelled('Forgot password?'));
      await tester.pumpAndSettle();
    }

    Finder sheetEmail() => find.descendant(
          of: find.byType(ForgotPasswordSheet),
          matching: find.byType(EditableText),
        );

    testWidgets('opens pre-filled with the sign-in email', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      await tester.enterText(fieldLabelled('Email'), '  pat@example.com ');
      await openSheet(tester);
      expect(find.text('Reset password'), findsOneWidget);
      expect(tester.widget<EditableText>(sheetEmail()).controller.text, 'pat@example.com');
    });

    testWidgets('empty or invalid email: error, nothing sent', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      await openSheet(tester);
      await tester.tap(buttonLabelled('Send reset link'));
      await tester.pump();
      expect(find.text('Enter your email'), findsOneWidget);

      await tester.enterText(sheetEmail(), 'abc');
      await tester.tap(buttonLabelled('Send reset link'));
      await tester.pump();
      expect(find.text('Enter an email like name@example.com'), findsOneWidget);
      expect(repo.resetCalls, isEmpty);
    });

    testWidgets('Send loads (only the sheet button), then closes and shows the SnackBar',
        (tester) async {
      final repo = FakeUserRepository()..resetGate = Completer<void>();
      await pumpAuth(tester, repo, _signIn(repo));
      await openSheet(tester);
      await tester.enterText(sheetEmail(), ' pat@example.com ');
      await tester.tap(buttonLabelled('Send reset link'));
      await tester.pump();

      expect(repo.resetCalls, ['pat@example.com']);
      expect(tester.widget<AppButton>(buttonLabelled('Send reset link')).isLoading, isTrue);
      expect(tester.widget<AppButton>(buttonLabelled('Sign in')).isLoading, isFalse,
          reason: 'the reset also emits SignInProcess; Sign in must not spin');

      repo.resetGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordSheet), findsNothing);
      expect(find.text(SignInScreen.resetSentMessage), findsOneWidget);
    });

    testWidgets('failure: error under the field, sheet stays open, editing clears it',
        (tester) async {
      final repo = FakeUserRepository()..resetError = Exception('AuthApiException(raw)');
      await pumpAuth(tester, repo, _signIn(repo));
      await openSheet(tester);
      await tester.enterText(sheetEmail(), 'pat@example.com');
      await tester.tap(buttonLabelled('Send reset link'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordSheet), findsOneWidget);
      expect(find.text(ForgotPasswordSheet.failureMessage), findsOneWidget);
      expect(find.textContaining('AuthApiException'), findsNothing);
      expect(tester.widget<AppButton>(buttonLabelled('Send reset link')).isLoading, isFalse);

      await tester.enterText(sheetEmail(), 'pat@example.co');
      // The field has helper text, so the error cross-fades back to it.
      await tester.pumpAndSettle();
      expect(find.text(ForgotPasswordSheet.failureMessage), findsNothing);
    });

    testWidgets('open and close three times without errors (controller disposed)', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _signIn(repo));
      for (var i = 0; i < 3; i++) {
        await openSheet(tester);
        await tester.tap(buttonLabelled('Cancel'));
        await tester.pumpAndSettle();
        expect(find.byType(ForgotPasswordSheet), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  });
}
