import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/appointment/views/book_appointment_screen.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/appointment/views/appointment_main_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/home/app_tab.dart';
import 'package:verdasense/screens/home/views/app_shell.dart';
import 'package:verdasense/screens/home/views/home_screen.dart';
import 'package:verdasense/screens/wounds/views/past_records_screen.dart';
import 'package:verdasense/screens/profile/views/edit_profile_screen.dart';
import 'package:verdasense/screens/profile/views/profile_screen.dart';
import 'package:verdasense/screens/upload/views/upload_main_screen.dart';
import 'package:verdasense/main.dart' show routeObserver;
import 'package:verdasense/screens/home/widgets/wound_summary_card.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/screens/wounds/widgets/wound_site_list_card.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';
import '../auth/auth_test_harness.dart';

class _FakeAppointments implements AppointmentRepository {
  int subscriptions = 0;

  @override
  Stream<List<Appointment>> getAppointments() {
    subscriptions++;
    return Stream.value(const []);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// AppButton draws its label with Text.rich, so match on the label.
Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is AppButton && w.label == label);

/// A bottom-nav item by its label (the same words appear in titles too).
Finder _nav(String label) =>
    find.descendant(of: find.byType(AppBottomNav), matching: find.text(label));

Future<void> _steps(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  late FakeWoundRepository wounds;
  late FakeUserRepository users;
  late AnalysisBloc analysis;
  late DashboardBloc dashboard;
  late _FakeAppointments appointments;

  setUp(() {
    wounds = FakeWoundRepository()
      ..holdSignLayers = true // no real image loads in shell tests
      ..emit(const [])
      ..emitComparisons(const []);
    users = FakeUserRepository();
    appointments = _FakeAppointments();
    analysis = AnalysisBloc(woundRepository: wounds);
    dashboard = DashboardBloc(woundRepository: wounds);
  });

  tearDown(() async {
    await wounds.close();
    await analysis.close();
    await dashboard.close();
  });

  Future<void> pumpShell(WidgetTester tester, {double width = 393}) async {
    // Navigation test at phone size; layout at 360pt / text scale 2.0 is
    // checked in home_screen_test and the component tests.
    tester.view.physicalSize = Size(width, 852) * tester.view.devicePixelRatio;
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
            BlocProvider.value(value: analysis),
            BlocProvider.value(value: dashboard),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            navigatorObservers: [routeObserver],
            home: const AppShell(),
          ),
        ),
      ),
    );
    users.emitUser(MyUser(userId: 'u1', email: 'pat@example.com', name: 'Pat'));
    await _steps(tester);
  }

  int currentTab(WidgetTester tester) =>
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).currentIndex;

  testWidgets('four tabs in AppTab order: Home, Wounds, Appointments, Profile', (tester) async {
    await pumpShell(tester);
    final nav = tester.widget<AppBottomNav>(find.byType(AppBottomNav));
    expect(nav.items.map((i) => i.label), ['Home', 'Wounds', 'Appointments', 'Profile']);
    expect(AppTab.values.map((t) => t.name), ['home', 'wounds', 'appointments', 'profile']);
    expect(currentTab(tester), AppTab.home.index);

    final stack = tester.widget<IndexedStack>(find.byType(IndexedStack).first);
    expect(stack.children, hasLength(4));
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(PastRecordsScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(AppointmentMainScreen, skipOffstage: false), findsOneWidget);
    expect(find.byType(ProfileScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('tapping nav items switches tabs; the Wounds tab has no second app bar',
      (tester) async {
    await pumpShell(tester);
    await tester.tap(_nav('Wounds'));
    await _steps(tester);
    expect(currentTab(tester), AppTab.wounds.index);
    expect(find.text('Past Records', skipOffstage: false), findsNothing,
        reason: 'the shell owns the Wounds top bar');

    await tester.tap(_nav('Profile'));
    await _steps(tester);
    expect(currentTab(tester), AppTab.profile.index);
  });

  testWidgets('switchTab(AppTab) from inside a tab', (tester) async {
    await pumpShell(tester);
    AppShell.of(tester.element(find.byType(HomeScreen)))!.switchTab(AppTab.appointments);
    await _steps(tester);
    expect(currentTab(tester), AppTab.appointments.index);
  });

  testWidgets('Home "Take first photo" pushes the upload flow; the tab stays Home',
      (tester) async {
    // 600pt: the old Upload screen (rebuilt last) overflows at phone width
    // with the test font. Home itself is checked at 360pt in home_screen_test.
    await pumpShell(tester, width: 600);
    await tester.tap(_button('Take first photo'));
    await _steps(tester);
    expect(find.byType(UploadMainScreen), findsOneWidget);
    expect(find.widgetWithText(AppTopBar, 'New wound check'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Cancel wound check'));
    await _steps(tester);
    expect(find.byType(UploadMainScreen), findsNothing);
    expect(currentTab(tester), AppTab.home.index);
  });

  testWidgets('Home has no Comparison tab any more (IA-6)', (tester) async {
    await pumpShell(tester);
    expect(find.text('Comparison'), findsNothing);
    expect(find.text('Overview'), findsNothing);
    expect(_button('Take first photo'), findsOneWidget);
  });

  testWidgets('Home "Book one" opens the Book screen on the shared AppointmentBloc (decision AQ)',
      (tester) async {
    await pumpShell(tester);
    // Called directly: at this test size the button sits under the nav bar.
    tester.widget<AppButton>(_button('Book one')).onPressed!();
    await _steps(tester);
    expect(find.byType(BookAppointmentScreen), findsOneWidget);
  });

  testWidgets('switching back to Home refreshes it (appointments re-read)', (tester) async {
    await pumpShell(tester);
    final before = appointments.subscriptions;
    await tester.tap(_nav('Appointments'));
    await _steps(tester);
    expect(currentTab(tester), AppTab.appointments.index);
    await tester.tap(_nav('Home'));
    // The refresh awaits cancelling the old subscriptions; with these fake
    // streams that needs real async time (the widget test clock is fake).
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await _steps(tester);
    }
    expect(appointments.subscriptions, greaterThan(before));
  });

  group('top bar (R1)', () {
    AppTopBar bar(WidgetTester tester) => tester.widget<AppTopBar>(find.byType(AppTopBar));

    testWidgets('Home: brand bar with the avatar; no bell', (tester) async {
      await pumpShell(tester);
      expect(bar(tester).variant, AppTopBarVariant.brand);
      expect(
        find.descendant(of: find.byType(AppTopBar), matching: find.byType(AppAvatar)),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.notifications_none_rounded), findsNothing);
      expect(find.byIcon(Icons.notifications), findsNothing);
      expect(find.byIcon(Icons.notifications_outlined), findsNothing);
    });

    testWidgets('Wounds and Appointments: title bar with the avatar', (tester) async {
      await pumpShell(tester);
      for (final (label, title) in [('Wounds', 'Wounds'), ('Appointments', 'Appointments')]) {
        await tester.tap(_nav(label));
        await _steps(tester);
        expect(bar(tester).variant, AppTopBarVariant.title);
        expect(bar(tester).title, title);
        expect(bar(tester).actions.whereType<AppAvatar>(), hasLength(1), reason: label);
      }
    });

    testWidgets('Profile: title bar without the avatar', (tester) async {
      await pumpShell(tester);
      await tester.tap(_nav('Profile'));
      await _steps(tester);
      expect(bar(tester).variant, AppTopBarVariant.title);
      expect(bar(tester).title, 'Profile');
      expect(bar(tester).actions, isEmpty);
    });

    testWidgets('avatar: initials from the profile name; "View profile" opens Profile',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShell(tester);
      final avatar = tester.widget<AppAvatar>(
          find.descendant(of: find.byType(AppTopBar), matching: find.byType(AppAvatar)));
      expect(avatar.name, 'Pat');
      expect(avatar.image, isNull, reason: 'no photo in the fake profile');
      expect(find.descendant(of: find.byType(AppTopBar), matching: find.text('P')),
          findsOneWidget);

      await tester.tap(find.bySemanticsLabel(AppShell.avatarSemanticLabel));
      await _steps(tester);
      expect(currentTab(tester), AppTab.profile.index);
      handle.dispose();
    });

    testWidgets('flat canvas: no gradient decorations in the shell', (tester) async {
      await pumpShell(tester);
      final gradients = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((d) => d.decoration is BoxDecoration && (d.decoration as BoxDecoration).gradient != null);
      expect(gradients, isEmpty);
    });
  });

  testWidgets('Book → "Go to Profile" → save name and phone → Book again: no banner (decision AT)', (tester) async {
    Finder banner() => find.textContaining(BookAppointmentScreen.profileMissing, findRichText: true);
    await pumpShell(tester); // Pat, no phone
    await tester.tap(_nav('Appointments'));
    await _steps(tester);
    await tester.tap(_button(AppShell.bookLabel));
    await _steps(tester);
    expect(banner(), findsOneWidget);

    await tester.tap(_button(BookAppointmentScreen.goToProfileLabel));
    await _steps(tester);
    expect(find.byType(BookAppointmentScreen), findsNothing, reason: 'Book closed');
    expect(find.byType(EditProfileScreen), findsOneWidget);

    final phone = find.byWidgetPredicate((w) => w is AppTextField && w.label == EditProfileScreen.phoneLabel);
    await tester.enterText(phone, '+60 12-345 6789');
    await tester.tap(_button(EditProfileScreen.saveLabel));
    await _steps(tester);
    expect(find.byType(EditProfileScreen), findsNothing);
    expect(currentTab(tester), AppTab.profile.index, reason: 'back on the Profile tab');
    expect(users.setUserDataCalls.single.phone, '+60 12-345 6789');

    await tester.tap(_nav('Appointments'));
    await _steps(tester);
    await tester.tap(_button(AppShell.bookLabel));
    await _steps(tester);
    expect(find.byType(BookAppointmentScreen), findsOneWidget);
    expect(banner(), findsNothing, reason: "Book's check passes with the saved name and phone");
  });

  group('Appointments tab (8c)', () {
    AppTopBar bar(WidgetTester tester) => tester.widget<AppTopBar>(find.byType(AppTopBar));

    testWidgets('bar: "Book" then the avatar; "Book" opens the Book screen', (tester) async {
      await pumpShell(tester);
      await tester.tap(_nav('Appointments'));
      await _steps(tester);
      expect(bar(tester).title, 'Appointments');
      final actions = bar(tester).actions;
      expect(actions, hasLength(2));
      expect((actions.first as AppButton).label, AppShell.bookLabel);
      expect(actions.last, isA<AppAvatar>());
      await tester.tap(_button(AppShell.bookLabel));
      await _steps(tester);
      expect(find.byType(BookAppointmentScreen), findsOneWidget);
    });

    testWidgets('switching to Appointments re-reads them', (tester) async {
      await pumpShell(tester);
      final before = appointments.subscriptions;
      await tester.tap(_nav('Appointments'));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
      expect(appointments.subscriptions, greaterThan(before));
    });
  });

  group('Wounds tab (R3)', () {
    AppTopBar bar(WidgetTester tester) => tester.widget<AppTopBar>(find.byType(AppTopBar));

    testWidgets('bar: "New wound" then the avatar', (tester) async {
      await pumpShell(tester);
      await tester.tap(_nav('Wounds'));
      await _steps(tester);
      expect(bar(tester).title, 'Wounds');
      final actions = bar(tester).actions;
      expect(actions, hasLength(2));
      expect((actions.first as AppButton).label, AppShell.newWoundLabel);
      expect(actions.last, isA<AppAvatar>());
    });

    testWidgets('"New wound" opens the upload flow (no site chosen)', (tester) async {
      // 600pt: the old Upload screen (rebuilt last) overflows at phone width.
      await pumpShell(tester, width: 600);
      await tester.tap(_nav('Wounds'));
      await _steps(tester);
      await tester.tap(_button(AppShell.newWoundLabel));
      await _steps(tester);
      expect(find.byType(UploadMainScreen), findsOneWidget);
    });

    testWidgets('switching to Wounds re-reads the wounds', (tester) async {
      await pumpShell(tester);
      final before = wounds.getWoundsCalls;
      await tester.tap(_nav('Wounds'));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
      expect(wounds.getWoundsCalls, greaterThan(before));
    });

    testWidgets('a row opens that wound\'s detail', (tester) async {
      wounds.emit([
        WoundImageModel(
          userId: 'u1',
          imageUrl: '',
          originalImageName: 'a.jpg',
          boxes: const [],
          createdAt: DateTime.utc(2026, 10, 14),
          woundType: 'Left leg',
        ),
      ]);
      await pumpShell(tester, width: 600);
      await tester.tap(_nav('Wounds'));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
      await tester.tap(find.byType(WoundSiteListCard));
      await _steps(tester);
      final detail = tester.widget<WoundDetailScreen>(find.byType(WoundDetailScreen));
      expect(detail.woundSite, 'Left leg');
    });

    testWidgets('returning from a pushed screen refreshes only the active tab', (tester) async {
      await pumpShell(tester);
      await tester.tap(_nav('Wounds'));
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
      final woundsBefore = wounds.getWoundsCalls;
      final homeBefore = appointments.subscriptions;

      final nav = Navigator.of(tester.element(find.byType(AppBottomNav)));
      nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('pushed'))));
      await _steps(tester);
      nav.pop();
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
      expect(wounds.getWoundsCalls, greaterThan(woundsBefore), reason: 'Wounds refreshed');
      expect(appointments.subscriptions, homeBefore, reason: 'Home (not active) untouched');
    });

    // Decision AJ: the shell is the only RouteAware listener, so closing the
    // wound detail must still refresh the tab it was opened from.
    WoundImageModel legCheck() => WoundImageModel(
          userId: 'u1',
          imageUrl: '',
          originalImageName: 'a.jpg',
          boxes: const [],
          createdAt: DateTime.utc(2026, 10, 14),
          woundType: 'Left leg',
        );

    Future<void> asyncSteps(WidgetTester tester) async {
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await _steps(tester);
      }
    }

    testWidgets('back from the wound detail refreshes Wounds (opened from Wounds)', (tester) async {
      wounds.emit([legCheck()]);
      await pumpShell(tester, width: 600);
      await tester.tap(_nav('Wounds'));
      await asyncSteps(tester);
      await tester.tap(find.byType(WoundSiteListCard));
      await asyncSteps(tester);
      expect(find.byType(WoundDetailScreen), findsOneWidget);

      final woundsBefore = wounds.getWoundsCalls;
      final homeBefore = appointments.subscriptions;
      await tester.tap(find.bySemanticsLabel('Back'));
      await asyncSteps(tester);
      expect(find.byType(WoundDetailScreen), findsNothing);
      expect(wounds.getWoundsCalls, greaterThan(woundsBefore), reason: 'Wounds refreshed');
      expect(appointments.subscriptions, homeBefore, reason: 'Home (not active) untouched');
    });

    testWidgets('back from the wound detail refreshes Home (opened from Home)', (tester) async {
      wounds.emit([legCheck()]);
      await pumpShell(tester, width: 600);
      await asyncSteps(tester);
      await tester.tap(find.byType(WoundSummaryCard));
      await asyncSteps(tester);
      expect(find.byType(WoundDetailScreen), findsOneWidget);

      final homeBefore = appointments.subscriptions;
      await tester.tap(find.bySemanticsLabel('Back'));
      await asyncSteps(tester);
      expect(find.byType(WoundDetailScreen), findsNothing);
      expect(appointments.subscriptions, greaterThan(homeBefore), reason: 'Home refreshed');
    });
  });
}
