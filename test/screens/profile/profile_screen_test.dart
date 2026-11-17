import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/views/edit_profile_screen.dart';
import 'package:verdasense/screens/profile/views/profile_screen.dart';
import 'package:verdasense/screens/profile/widgets/change_password_dialog.dart';
import 'package:verdasense/theme/app_theme.dart';

import '../auth/auth_test_harness.dart';

typedef S = ProfileScreen;
typedef E = EditProfileScreen;

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);
Finder _field(String label) => find.byWidgetPredicate((w) => w is AppTextField && w.label == label);

MyUser _user({String name = 'Pat Tan', String? phone = '012-345 6789', String? dob = '1985-08-18'}) =>
    MyUser(userId: 'u1', email: 'pat@example.com', name: name, phone: phone, dateOfBirth: dob);

void main() {
  late FakeUserRepository users;
  late ProfileBloc bloc;
  late List<String?> picks;

  setUp(() {
    users = FakeUserRepository();
    picks = [];
  });
  tearDown(() => bloc.close());

  Future<void> steps(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> pump(
    WidgetTester tester, {
    MyUser? user,
    double width = 393,
    double height = 1200,
    double textScale = 1,
    Future<String?> Function()? pickPhoto,
  }) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    bloc = ProfileBloc(userRepository: users)..add(ProfileStarted(user ?? _user()));
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => AuthenticationBloc(userRepository: users),
        child: BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Scaffold(
              body: ProfileScreen(
                pickPhoto: pickPhoto ??
                    () async {
                      picks.add('picked');
                      return '/tmp/new.jpg';
                    },
              ),
            ),
          ),
        ),
      ),
    );
    await steps(tester, 2);
  }

  group('Profile tab', () {
    testWidgets('header, details, security, sign out; no clinic or preference rows', (tester) async {
      await pump(tester);
      expect(find.byType(AppAvatar), findsOneWidget);
      expect(find.text('Pat Tan'), findsWidgets);
      expect(find.text('pat@example.com'), findsOneWidget);
      expect(_button(S.editLabel), findsOneWidget);
      expect(find.text('012-345 6789'), findsOneWidget);
      expect(find.textContaining('18'), findsWidgets, reason: 'date of birth shown formatted');
      expect(find.text(S.changePasswordLabel), findsOneWidget);
      expect(find.text(S.signOutLabel), findsOneWidget);
      expect(find.textContaining(S.missingMessage, findRichText: true), findsNothing);
      for (final gone in ['My clinic', 'Clinic Location', 'Preferences', 'Notifications', 'Data and privacy']) {
        expect(find.textContaining(gone), findsNothing, reason: gone);
      }
    });

    testWidgets('missing phone: banner with "Add details", "Not added" rows', (tester) async {
      await pump(tester, user: _user(phone: null, dob: null));
      expect(find.textContaining(S.missingMessage, findRichText: true), findsOneWidget);
      expect(find.text(S.notAdded), findsNWidgets(2), reason: 'phone and date of birth');
      await tester.tap(_button(S.addDetailsLabel));
      await steps(tester);
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('a details row opens Edit profile', (tester) async {
      await pump(tester);
      await tester.tap(find.text(S.phoneLabel));
      await steps(tester);
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('sign out: Cancel does nothing; confirm signs out', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text(S.signOutLabel));
      await tester.tap(find.text(S.signOutLabel));
      await steps(tester);
      expect(find.text(S.signOutTitle), findsOneWidget);
      expect(find.text(S.signOutMessage), findsOneWidget);
      await tester.tap(_button(S.signOutCancel));
      await steps(tester);
      expect(users.logOutCalls, 0);

      await tester.tap(find.text(S.signOutLabel));
      await steps(tester);
      await tester.tap(_button(S.signOutLabel));
      await steps(tester);
      expect(users.logOutCalls, 1);
    });

    testWidgets('sign-out failure: readable SnackBar', (tester) async {
      users.logOutError = Exception('SocketException: raw');
      await pump(tester);
      await tester.ensureVisible(find.text(S.signOutLabel));
      await tester.tap(find.text(S.signOutLabel));
      await steps(tester);
      await tester.tap(_button(S.signOutLabel));
      await steps(tester);
      expect(find.text(S.signOutFailed), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
    });

    testWidgets('photo: picking sends it; picker and upload failures are readable', (tester) async {
      await pump(tester);
      await tester.tap(find.byIcon(Icons.photo_camera));
      await steps(tester);
      expect(picks, ['picked']);
      expect(users.setUserDataCalls.single.profileImageUrl, 'u1/profile_u1.jpg');
    });

    testWidgets('photo upload failure: readable SnackBar', (tester) async {
      users.uploadError = Exception('StorageException: raw');
      await pump(tester);
      await tester.tap(find.byIcon(Icons.photo_camera));
      await steps(tester);
      expect(find.text(S.photoFailed), findsOneWidget);
      expect(find.textContaining('StorageException'), findsNothing);
    });

    testWidgets('photo picker failure: readable SnackBar', (tester) async {
      await pump(tester, pickPhoto: () async => throw Exception('PlatformException: raw'));
      await tester.tap(find.byIcon(Icons.photo_camera));
      await steps(tester);
      expect(find.text(S.photoPickFailed), findsOneWidget);
    });
  });

  group('Edit profile', () {
    Future<void> openEdit(WidgetTester tester, {MyUser? user, double width = 393, double textScale = 1}) async {
      await pump(tester, user: user, width: width, textScale: textScale);
      await tester.tap(_button(S.editLabel));
      await steps(tester);
    }

    testWidgets('prefilled; name and phone required with readable errors', (tester) async {
      await openEdit(tester);
      expect(tester.widget<AppTextField>(_field(E.nameLabel)).controller.text, 'Pat Tan');
      await tester.enterText(_field(E.nameLabel), '  ');
      await tester.enterText(_field(E.phoneLabel), 'call me');
      await tester.tap(_button(E.saveLabel));
      await steps(tester);
      expect(find.text(E.nameRequired), findsOneWidget);
      expect(find.text(E.phoneInvalid), findsOneWidget);
      expect(users.setUserDataCalls, isEmpty);
    });

    test('phone rule: digits, spaces, + and -; 7 to 15 digits', () {
      expect(E.validatePhone('+60 12-345 6789'), isNull);
      expect(E.validatePhone('0123456'), isNull);
      expect(E.validatePhone('012345'), E.phoneInvalid);
      expect(E.validatePhone('1234567890123456'), E.phoneInvalid);
      expect(E.validatePhone('012 345 abc'), E.phoneInvalid);
      expect(E.validatePhone(''), E.phoneInvalid);
    });

    testWidgets('save: sends the values, says so, closes', (tester) async {
      await openEdit(tester, user: _user(phone: null));
      await tester.enterText(_field(E.phoneLabel), '+60 12-345 6789');
      await tester.tap(_button(E.saveLabel));
      await steps(tester);
      expect(users.setUserDataCalls.single.phone, '+60 12-345 6789');
      expect(users.setUserDataCalls.single.dateOfBirth, '1985-08-18');
      expect(find.text(E.savedMessage), findsOneWidget);
      expect(find.byType(EditProfileScreen), findsNothing);
      expect(find.text('+60 12-345 6789'), findsOneWidget, reason: 'Profile shows the saved phone');
      expect(find.textContaining(S.missingMessage, findRichText: true), findsNothing);
    });

    testWidgets('clearing the date of birth saves null', (tester) async {
      await openEdit(tester);
      await tester.tap(find.byTooltip(E.clearDobLabel));
      await tester.pump();
      await tester.tap(_button(E.saveLabel));
      await steps(tester);
      expect(users.setUserDataCalls.single.dateOfBirth, isNull);
    });

    testWidgets('save failure: readable message, stays open with what was typed', (tester) async {
      users.setUserDataError = Exception('PostgrestException: raw');
      await openEdit(tester);
      await tester.enterText(_field(E.nameLabel), 'Typed name');
      await tester.tap(_button(E.saveLabel));
      await steps(tester);
      expect(find.text(E.saveFailedMessage), findsOneWidget);
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.byType(EditProfileScreen), findsOneWidget);
      expect(tester.widget<AppTextField>(_field(E.nameLabel)).controller.text, 'Typed name');
    });
  });

  group('Change password', () {
    Future<void> openDialog(WidgetTester tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text(S.changePasswordLabel));
      await tester.tap(find.text(S.changePasswordLabel));
      await steps(tester);
      expect(find.byType(ChangePasswordDialog), findsOneWidget);
    }

    Future<void> submit(WidgetTester tester, String a, String b) async {
      await tester.enterText(_field(ChangePasswordDialog.newLabel), a);
      await tester.enterText(_field(ChangePasswordDialog.confirmLabel), b);
      await tester.tap(_button(ChangePasswordDialog.submitLabel));
      await steps(tester);
    }

    testWidgets('rules: both fields, 8+ characters, must match', (tester) async {
      await openDialog(tester);
      await submit(tester, '', '');
      expect(find.text(ChangePasswordDialog.fillBoth), findsOneWidget);
      await submit(tester, 'short', 'short');
      expect(find.text(ChangePasswordDialog.tooShort), findsOneWidget);
      await submit(tester, 'longenough1', 'longenough2');
      expect(find.text(ChangePasswordDialog.noMatch), findsOneWidget);
      expect(users.updateCalls, isEmpty);
    });

    testWidgets('failure is readable, never raw', (tester) async {
      users.updateError = Exception('AuthApiException(message: weak, statusCode: 422)');
      await openDialog(tester);
      await submit(tester, 'longenough1', 'longenough1');
      expect(find.text(ChangePasswordDialog.failed), findsOneWidget);
      expect(find.textContaining('AuthApiException'), findsNothing);
    });

    test('"same as old password" gets its own copy', () {
      expect(ChangePasswordDialog.failureCopy('New password should be different from the old password.'),
          ChangePasswordDialog.samePassword);
      expect(ChangePasswordDialog.failureCopy('anything else'), ChangePasswordDialog.failed);
    });

    testWidgets('success: password updated, then signed out; the dialog does not pop itself', (tester) async {
      await openDialog(tester);
      await submit(tester, 'longenough1', 'longenough1');
      expect(users.updateCalls, ['longenough1']);
      expect(users.logOutCalls, 1);
      // Here nothing closes it (no app_view); in the app, sign-out does.
      expect(find.byType(ChangePasswordDialog), findsOneWidget);
    });
  });

  group('layout at 360pt, text scale 2.0', () {
    testWidgets('Profile tab (with the banner)', (tester) async {
      await pump(tester, user: _user(phone: null), width: 360, height: 800, textScale: 2);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Edit profile', (tester) async {
      await pump(tester, width: 360, height: 800, textScale: 2);
      await tester.tap(_button(S.editLabel));
      await steps(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_button(E.saveLabel));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Change password and sign-out dialogs', (tester) async {
      await pump(tester, width: 360, height: 800, textScale: 2);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text(S.changePasswordLabel), 200, scrollable: list);
      await tester.tap(find.text(S.changePasswordLabel));
      await steps(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_button(ChangePasswordDialog.cancelLabel));
      await tester.tap(_button(ChangePasswordDialog.cancelLabel));
      await steps(tester);

      await tester.scrollUntilVisible(find.text(S.signOutLabel), 200, scrollable: list);
      await tester.tap(find.text(S.signOutLabel));
      await steps(tester);
      expect(find.text(S.signOutTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
