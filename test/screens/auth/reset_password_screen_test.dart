import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/auth/blocs/reset_password_bloc.dart';
import 'package:verdasense/screens/auth/views/reset_password_screen.dart';

import 'auth_test_harness.dart';

Widget _reset(FakeUserRepository repo) => BlocProvider(
      create: (_) => ResetPasswordBloc(repo),
      child: const ResetPasswordScreen(),
    );

Future<void> _tapUpdate(WidgetTester tester) async {
  await tester.ensureVisible(buttonLabelled('Update password'));
  await tester.tap(buttonLabelled('Update password'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('top bar and labelled fields', (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _reset(repo));
    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.text('New password'), findsNWidgets(2), reason: 'bar title + field label');
    expect(find.widgetWithText(AppTextField, 'Confirm new password'), findsOneWidget);
    expect(find.text('Set a new password for your account.'), findsOneWidget);
  });

  testWidgets('validators: empty, weak, mismatch; nothing sent', (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _reset(repo));
    await _tapUpdate(tester);
    expect(find.text('Create a password'), findsOneWidget);
    expect(find.text('Re-enter your password'), findsOneWidget);

    await tester.enterText(fieldLabelled('New password'), 'weakpass');
    await tester.enterText(fieldLabelled('Confirm new password'), 'other');
    await _tapUpdate(tester);
    expect(find.text("Your password doesn't meet all the rules"), findsOneWidget);
    expect(find.text("Passwords don't match"), findsOneWidget);
    expect(repo.updateCalls, isEmpty);
  });

  testWidgets('success: trimmed password sent, SnackBar, autofill finished, no blank screen',
      (tester) async {
    final repo = FakeUserRepository();
    await pumpAuth(tester, repo, _reset(repo));
    await tester.enterText(fieldLabelled('New password'), 'CareRecovery2026! ');
    await tester.enterText(fieldLabelled('Confirm new password'), 'CareRecovery2026! ');
    await _tapUpdate(tester);

    expect(repo.updateCalls, ['CareRecovery2026!']);
    expect(find.text(ResetPasswordScreen.successMessage), findsOneWidget);
    expect(finishedAutofill(tester), isTrue);
    // It's the root route here: maybePop must not leave an empty navigator.
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failure: fixed copy, never the raw exception', (tester) async {
    final repo = FakeUserRepository()..updateError = Exception('AuthSessionMissingException');
    await pumpAuth(tester, repo, _reset(repo));
    await tester.enterText(fieldLabelled('New password'), 'CareRecovery2026!');
    await tester.enterText(fieldLabelled('Confirm new password'), 'CareRecovery2026!');
    await _tapUpdate(tester);

    expect(find.text(ResetPasswordScreen.failureMessage), findsOneWidget);
    expect(find.textContaining('AuthSessionMissingException'), findsNothing);
    expect(finishedAutofill(tester), isFalse);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('no overflow at 360px, text scale $scale', (tester) async {
      final repo = FakeUserRepository();
      await pumpAuth(tester, repo, _reset(repo), width: 360, height: 640, textScale: scale);
      await _tapUpdate(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
