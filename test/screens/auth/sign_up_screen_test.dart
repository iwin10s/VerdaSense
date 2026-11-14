import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/blocs/sign_up_bloc/sign_up_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/auth/views/sign_up_screen.dart';

import 'auth_test_harness.dart';

Widget _signUp(FakeUserRepository repo) => BlocProvider(
      create: (_) => SignUpBloc(repo),
      child: const SignUpScreen(),
    );

const _goodPassword = 'CareRecovery2026!';

Future<void> _fillValid(WidgetTester tester) async {
  await tester.enterText(fieldLabelled('Full name'), 'Test Person');
  await tester.enterText(fieldLabelled('Email'), 'new@example.com');
  await tester.enterText(fieldLabelled('Password'), _goodPassword);
  await tester.enterText(fieldLabelled('Confirm password'), _goodPassword);
  await tester.pump();
}

Future<void> _tapCreate(WidgetTester tester) async {
  await tester.ensureVisible(buttonLabelled('Create account'));
  await tester.tap(buttonLabelled('Create account'));
  await tester.pumpAndSettle();
}

Finder _dialogScrollable() =>
    find.descendant(of: find.byType(AppDialog), matching: find.byType(Scrollable)).first;

Future<void> _acceptTerms(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.byType(Checkbox), 100, scrollable: _dialogScrollable());
  await tester.tap(find.byType(Checkbox));
  await tester.pump();
  await tester.tap(buttonLabelled('Accept and create account'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('checklist rows switch from not met to met while typing', (tester) async {
    final handle = tester.ensureSemantics();
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _signUp(repo));

    for (final rule in ['8+ characters', 'Upper and lowercase', 'A number and symbol']) {
      expect(find.bySemanticsLabel('$rule, not met'), findsOneWidget, reason: rule);
    }
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(3));

    await tester.enterText(fieldLabelled('Password'), 'abcdefgh');
    await tester.pump();
    expect(find.bySemanticsLabel('8+ characters, met'), findsOneWidget);
    expect(find.bySemanticsLabel('Upper and lowercase, not met'), findsOneWidget);

    await tester.enterText(fieldLabelled('Password'), _goodPassword);
    await tester.pump();
    for (final rule in ['8+ characters', 'Upper and lowercase', 'A number and symbol']) {
      expect(find.bySemanticsLabel('$rule, met'), findsOneWidget, reason: rule);
    }
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
    handle.dispose();
  });

  testWidgets('validators: empty fields, weak password, mismatch', (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _signUp(repo));
    await _tapCreate(tester);
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Create a password'), findsNWidgets(2), reason: 'hint + error');
    expect(find.text('Re-enter your password'), findsNWidgets(2), reason: 'hint + error');

    await tester.enterText(fieldLabelled('Full name'), 'x' * 31);
    await tester.enterText(fieldLabelled('Password'), 'weakpass');
    await tester.enterText(fieldLabelled('Confirm password'), 'different');
    await _tapCreate(tester);
    expect(find.text('Use 30 characters or fewer'), findsOneWidget);
    expect(find.text("Your password doesn't meet all the rules"), findsOneWidget);
    expect(find.text("Passwords don't match"), findsOneWidget);
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('Terms: primary disabled until ticked; Cancel sends nothing', (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _signUp(repo));
    await _fillValid(tester);
    await _tapCreate(tester);

    expect(find.text('Terms & Medical Disclaimer'), findsOneWidget);
    for (final term in SignUpScreen.terms) {
      expect(find.text('• $term'), findsOneWidget);
    }
    expect(tester.widget<AppButton>(buttonLabelled('Accept and create account')).onPressed, isNull);

    // Barrier tap doesn't dismiss it.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsOneWidget);

    await tester.tap(buttonLabelled('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(repo.signUpCalls, isEmpty);
  });

  testWidgets('success: returns to Sign in with the banner and email; never enters the app',
      (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _signUp(repo));
    await _fillValid(tester);
    await _tapCreate(tester);
    await _acceptTerms(tester);

    expect(repo.signUpCalls, hasLength(1));
    final (user, password) = repo.signUpCalls.single;
    expect((user.email, user.name, password), ('new@example.com', 'Test Person', _goodPassword));
    expect(MyUser.empty.email, isEmpty, reason: 'the shared empty user is not mutated');
    expect(MyUser.empty.name, isEmpty);
    expect(finishedAutofill(tester), isTrue);

    expect(find.byType(SignUpScreen), findsNothing);
    final signIn = tester.widget<SignInScreen>(find.byType(SignInScreen));
    expect(signIn.showConfirmEmailBanner, isTrue);
    expect(signIn.initialEmail, 'new@example.com');
    expect(find.text(SignInScreen.confirmEmailMessage), findsOneWidget);
    expect(tester.widget<EditableText>(fieldLabelled('Email')).controller.text, 'new@example.com');
    expect(find.textContaining('Account created'), findsNothing);
    expect(find.textContaining('Welcome'), findsNothing);
  });

  testWidgets('failure: the danger banner shows and the form stays', (tester) async {
    final repo = FakeUserRepository()..signUpError = Exception('AuthRetryableFetchException');
    await pumpAuth(tester, repo, _signUp(repo));
    await _fillValid(tester);
    await _tapCreate(tester);
    await _acceptTerms(tester);

    final banner = tester.widget<InfoBanner>(find.byType(InfoBanner));
    expect(banner.tone, InfoBannerTone.danger);
    expect(banner.message, SignUpScreen.failureMessage);
    expect(find.textContaining('AuthRetryableFetchException'), findsNothing);
    expect(find.byType(SignUpScreen), findsOneWidget);
    expect(finishedAutofill(tester), isFalse);
    expect(tester.widget<AppButton>(buttonLabelled('Create account')).isLoading, isFalse);
  });

  testWidgets('"Sign in" link opens Sign in without the banner', (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _signUp(repo));
    await tester.ensureVisible(buttonLabelled('Sign in'));
    await tester.tap(buttonLabelled('Sign in'));
    await tester.pumpAndSettle();
    final signIn = tester.widget<SignInScreen>(find.byType(SignInScreen));
    expect(signIn.showConfirmEmailBanner, isFalse);
    expect(signIn.initialEmail, isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('no overflow at 360px, text scale $scale (form, failure banner, Terms)',
        (tester) async {
      final repo = FakeUserRepository()..signUpError = Exception('x');
      await pumpAuth(tester, repo, _signUp(repo), width: 360, height: 780, textScale: scale);
      await _fillValid(tester);
      await _tapCreate(tester);
      expect(tester.takeException(), isNull);
      await _acceptTerms(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(InfoBanner), findsOneWidget);
    });
  }
}
