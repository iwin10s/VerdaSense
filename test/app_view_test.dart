import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/app_view.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/blocs/theme_bloc/theme_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/appointment/views/book_appointment_screen.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/auth/views/sign_up_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/views/app_shell.dart';
import 'package:verdasense/screens/profile/views/profile_screen.dart';
import 'package:wound_repository/wound_repository.dart';

import 'screens/auth/auth_test_harness.dart';
import 'support/fake_wound_repository.dart';

/// Counts getAppointments() subscriptions: HomeBloc and AppointmentBloc each
/// subscribe once per shell.
class _FakeAppointments implements AppointmentRepository {
  int subscriptions = 0;

  @override
  Stream<List<Appointment>> getAppointments() {
    subscriptions++;
    return Stream.value(const []);
  }

  @override
  Future<ClinicSettings?> getClinicSettings() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

Future<void> _steps(WidgetTester tester, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

MyUser _user(String id) => MyUser(userId: id, email: '$id@example.com', name: 'Pat $id', phone: '012');

/// The whole signed-in / signed-out switch (decision AS): MyAppView with the
/// real AuthenticationBloc, Analysis and Dashboard, and a fake user stream.
void main() {
  late FakeWoundRepository wounds;
  late FakeUserRepository users;
  late _FakeAppointments appointments;
  late AnalysisBloc analysis;
  late DashboardBloc dashboard;

  setUp(() {
    wounds = FakeWoundRepository()
      ..holdSignLayers = true
      ..emit([fakeCheck('a1', site: 'Leg', at: DateTime(2026, 11, 1))])
      ..emitComparisons(const []);
    users = FakeUserRepository();
    appointments = _FakeAppointments();
  });

  tearDown(() async {
    await wounds.close();
    await analysis.close();
    await dashboard.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    // Created here, inside the test's fake clock (setUp runs outside it, so
    // their stream work would only run after the test).
    analysis = AnalysisBloc(woundRepository: wounds);
    dashboard = DashboardBloc(woundRepository: wounds);
    tester.view.physicalSize = const Size(393, 852) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<WoundRepository>.value(value: wounds),
          RepositoryProvider<AppointmentRepository>.value(value: appointments),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => AuthenticationBloc(userRepository: users)),
            BlocProvider(create: (_) => ThemeBloc()),
            BlocProvider.value(value: analysis),
            BlocProvider.value(value: dashboard),
          ],
          child: const MyAppView(),
        ),
      ),
    );
    await tester.pump();
  }

  /// Like launch: the repository emits the signed-in user twice (its
  /// constructor and Supabase's initialSession), as different objects.
  Future<void> launchSignedIn(WidgetTester tester, String id) async {
    await pumpApp(tester);
    expect(find.byType(SignInScreen), findsOneWidget, reason: 'status unknown at first');
    users.emitUser(_user(id));
    users.emitUser(_user(id));
    await _steps(tester);
  }

  testWidgets('launch: one shell, one set of tab blocs, 4 wound streams', (tester) async {
    await launchSignedIn(tester, 'u1');
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
    expect(wounds.getWoundsCalls, 4, reason: 'Analysis, Dashboard, Home, Wounds');
    expect(wounds.watchDoctorNotesCalls, 1, reason: 'Dashboard only');
    expect(appointments.subscriptions, 2, reason: 'HomeBloc + AppointmentBloc, one shell');
  });

  testWidgets('sign-out: sign-in screen, shell gone, Analysis and Dashboard cleared', (tester) async {
    await launchSignedIn(tester, 'u1');
    expect(dashboard.state.allWounds, isNotEmpty);

    users.emitUser(MyUser.empty);
    await _steps(tester);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(dashboard.state.allWounds, isEmpty, reason: "the previous account's list is dropped");
    expect(analysis.state.latestWound, isNull);
  });

  testWidgets('account switch: one new shell, 4 more streams, no data from account A', (tester) async {
    await launchSignedIn(tester, 'u1');
    final calls = wounds.getWoundsCalls;
    final subs = appointments.subscriptions;

    users.emitUser(MyUser.empty);
    await _steps(tester);
    expect(dashboard.state.allWounds, isEmpty);

    wounds.emit([fakeCheck('b1', site: 'Arm', at: DateTime(2026, 11, 2))]);
    users.emitUser(_user('u2'));
    await _steps(tester);
    expect(find.byType(AppShell), findsOneWidget);
    expect(wounds.getWoundsCalls - calls, 4);
    expect(appointments.subscriptions - subs, 2);
    expect(dashboard.state.allWounds.map((w) => w.originalImageName), ['b1']);
  });

  testWidgets('a repeated "signed in" (same user again) starts nothing new', (tester) async {
    await launchSignedIn(tester, 'u1');
    final calls = wounds.getWoundsCalls;
    users.emitUser(_user('u1'));
    await _steps(tester);
    expect(wounds.getWoundsCalls, calls);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('sign-out with Book open: Book closes, sign-in screen shown', (tester) async {
    await launchSignedIn(tester, 'u1');
    // The shell's own "Book" (any context under the shell works).
    final inShell = tester.element(find.byType(AppBottomNav));
    AppShell.of(inShell)!.openBookAppointment(inShell);
    await _steps(tester);
    expect(find.byType(BookAppointmentScreen), findsOneWidget);

    users.emitUser(MyUser.empty); // sign-out or an expired session
    await _steps(tester);
    expect(find.byType(BookAppointmentScreen), findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('Profile → Sign out → confirm: sign-in screen, nothing left on top', (tester) async {
    await launchSignedIn(tester, 'u1');
    await tester.tap(find.descendant(of: find.byType(AppBottomNav), matching: find.text('Profile')));
    await _steps(tester);
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text(ProfileScreen.signOutLabel), 200, scrollable: list);
    await tester.tap(find.text(ProfileScreen.signOutLabel));
    await _steps(tester);
    await tester.tap(_button(ProfileScreen.signOutLabel)); // the dialog's confirm
    await _steps(tester);
    expect(users.logOutCalls, 1);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
    expect(find.text(ProfileScreen.signOutTitle), findsNothing, reason: 'dialog closed too');
  });

  group('sign-up', () {
    testWidgets('Create account opens over Sign in; its "Sign in" goes back', (tester) async {
      await pumpApp(tester);
      users.emitUser(MyUser.empty);
      await _steps(tester);
      await tester.ensureVisible(_button('Create account'));
      await tester.tap(_button('Create account'));
      await _steps(tester);
      expect(find.byType(SignUpScreen), findsOneWidget);

      await tester.ensureVisible(_button('Sign in'));
      await tester.tap(_button('Sign in'));
      await _steps(tester);
      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(SignInScreen), findsOneWidget, reason: 'back to the one Sign in, not a second copy');
    });

    testWidgets('signing in from a screen pushed over the home screen still lands in the shell', (tester) async {
      await pumpApp(tester);
      users.emitUser(MyUser.empty);
      await _steps(tester);
      await tester.ensureVisible(_button('Create account'));
      await tester.tap(_button('Create account'));
      await _steps(tester);
      expect(find.byType(SignUpScreen), findsOneWidget);

      // E.g. confirmed the email elsewhere, then the session arrives.
      users.emitUser(_user('u1'));
      await _steps(tester);
      expect(find.byType(SignUpScreen), findsNothing);
      expect(find.byType(AppShell), findsOneWidget);
      expect(wounds.getWoundsCalls, 4);
    });
  });
}
