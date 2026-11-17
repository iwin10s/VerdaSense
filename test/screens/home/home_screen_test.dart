import 'dart:async';

import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_repository/home_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/home/views/home_screen.dart';
import 'package:verdasense/screens/home/widgets/greeting_card.dart';
import 'package:verdasense/screens/home/widgets/next_appointment_section.dart';
import 'package:verdasense/screens/home/widgets/wound_summary_card.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../support/fake_wound_repository.dart';
import '../auth/auth_test_harness.dart';

class _Appointments implements AppointmentRepository {
  final controller = StreamController<List<Appointment>>.broadcast();
  ClinicSettings? clinic;

  @override
  Stream<List<Appointment>> getAppointments() => controller.stream;

  @override
  Future<ClinicSettings?> getClinicSettings() async => clinic;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// AppButton draws its label with Text.rich, so match on the label.
Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

WoundImageModel _check(String name, {String? site, required DateTime at, double? ppc, double side = 10}) =>
    WoundImageModel(
      userId: 'u1',
      // Empty: no real image load (the cache plugin isn't available in tests).
      imageUrl: '',
      originalImageName: name,
      boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
      createdAt: at,
      woundType: site,
      pixelsPerCm: ppc,
    );

void main() {
  late FakeWoundRepository wounds;
  late _Appointments appointments;
  late HomeBloc home;
  late ProfileBloc profile;

  setUp(() {
    wounds = FakeWoundRepository();
    appointments = _Appointments();
    home = HomeBloc(
      homeRepository: SupabaseHomeRepo(woundRepository: wounds),
      appointmentRepository: appointments,
    );
    profile = ProfileBloc(userRepository: FakeUserRepository());
  });

  tearDown(() async {
    await home.close();
    await profile.close();
    await wounds.close();
    await appointments.controller.close();
  });

  // The bloc's streams need real async time (the widget test clock is fake),
  // as in app_shell_test.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    String name = 'Wing Teng',
    String? clinic,
    double width = 393,
    double height = 2000,
    double textScale = 1.0,
    DateTime? now,
  }) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    profile.add(ProfileStarted(MyUser(userId: 'u1', email: 'w@example.com', name: name, clinicName: clinic)));
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: home),
          BlocProvider.value(value: profile),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(body: HomeScreen(clock: () => now ?? DateTime(2026, 11, 15, 9))),
        ),
      ),
    );
    home.add(const HomeStarted());
    await settle(tester);
  }

  testWidgets('loading: greeting + loading state', (tester) async {
    await pumpHome(tester);
    // No wounds emitted yet: still loading.
    expect(find.text('Good morning, Wing Teng'), findsOneWidget);
    expect(find.text('Loading your wounds…'), findsOneWidget);
  });

  testWidgets('error: calm message and "Try again" re-subscribes', (tester) async {
    await pumpHome(tester);
    wounds.fail(Exception('socket closed'));
    await settle(tester);
    expect(find.text("Couldn't load your wounds"), findsOneWidget);
    expect(find.textContaining('socket'), findsNothing, reason: 'raw errors are not shown');

    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10)]);
    await tester.tap(_button('Try again'));
    await settle(tester);
    expect(find.text('Monitored wounds'), findsOneWidget);
  });

  testWidgets('new patient: welcome, first-photo card, appointment card', (tester) async {
    await pumpHome(tester);
    wounds.emit(const []);
    await settle(tester);
    expect(find.text('Welcome, Wing Teng'), findsOneWidget);
    expect(find.text(HomeScreen.newPatientMessage), findsOneWidget);
    expect(find.text('Start tracking your wound'), findsOneWidget);
    expect(_button('Take first photo'), findsOneWidget);
    expect(find.text('No upcoming appointments'), findsOneWidget);
    expect(_button('Book one'), findsOneWidget);
    expect(_button(HomeScreen.newWoundCheckLabel), findsNothing);
  });

  testWidgets('returning: greeting by time, last check, "2 wounds", caption, button',
      (tester) async {
    await pumpHome(tester, now: DateTime(2026, 11, 15, 19));
    wounds.emit([
      _check('b.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10, side: 40),
      _check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 7), ppc: 10, side: 50),
      _check('c.jpg', at: DateTime(2026, 9, 3)),
    ]);
    await settle(tester);
    expect(find.text('Good evening, Wing Teng'), findsOneWidget);
    expect(find.text('Last check: 14\u00A0Oct\u00A02026'), findsOneWidget);
    expect(find.text('2 wounds'), findsOneWidget);
    expect(find.byType(WoundSummaryCard), findsNWidgets(2));
    expect(find.text(HomeScreen.aiCaption), findsOneWidget);
    expect(_button(HomeScreen.newWoundCheckLabel), findsOneWidget);
  });

  testWidgets('card: cm² area, change since the earlier check, cache key', (tester) async {
    await pumpHome(tester);
    // 40×40 px at 10 px/cm = 16 cm²; earlier 50×50 = 25 cm².
    wounds.emit([
      _check('b.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10, side: 40),
      _check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 7), ppc: 10, side: 50),
    ]);
    await settle(tester);
    expect(find.text('1 wound'), findsOneWidget);
    // No tissue data: box area, shown "approx." (T-c, decision AL).
    expect(find.text('16.0 cm²', findRichText: true), findsOneWidget);
    expect(find.text(MetricValue.approxCaption), findsOneWidget);
    final chip = tester.widget<AreaDeltaChip>(find.byType(AreaDeltaChip));
    expect(chip.delta, closeTo(-9, 1e-9));
    expect(chip.unit, DeltaUnit.cm2);
    expect(chip.suffix, 'since 7\u00A0Oct', reason: 'year omitted in the current year');
    expect(chip.approximate, isTrue, reason: 'box-based change');
    final thumb = tester.widget<WoundThumbnail>(find.byType(WoundThumbnail));
    expect(thumb.cacheKey, 'u1/b.jpg');
  });

  testWidgets('card: px² without a scale; no change shown without an earlier comparable check',
      (tester) async {
    await pumpHome(tester);
    wounds.emit([
      _check('b.jpg', site: 'Arm', at: DateTime(2026, 10, 14), side: 20),
      _check('a.jpg', site: 'Arm', at: DateTime(2026, 10, 7), ppc: 10, side: 50),
    ]);
    await settle(tester);
    expect(find.text('400 px²', findRichText: true), findsOneWidget);
    expect(find.text(MetricValue.noScaleCaption), findsOneWidget);
    expect(find.text(MetricValue.approxCaption), findsOneWidget);
    expect(find.byType(AreaDeltaChip), findsNothing, reason: 'px² is never compared with cm²');
  });

  testWidgets('checks without a wound type show "Unnamed wound"', (tester) async {
    await pumpHome(tester);
    wounds.emit([_check('a.jpg', at: DateTime(2026, 10, 14))]);
    await settle(tester);
    expect(find.text('Unnamed wound'), findsOneWidget);
    expect(find.text('Default Wound'), findsNothing);
  });

  testWidgets('card is one button labelled with name, area and "View wound details"',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pumpHome(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10)]);
    await settle(tester);
    final node = tester.getSemantics(find.byType(WoundSummaryCard));
    expect(node.label,
        'Left leg, Not enough checks yet, approximately 1.0 cm², from the box you drew, View wound details',
        reason: 'one summary, nothing read twice');
    expect(node.flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  Appointment appointmentAt(String time, {AppointmentType type = AppointmentType.inClinic, String? meetLink}) =>
      Appointment(
        id: '1',
        userId: 'u1',
        date: DateTime(2099, 10, 23),
        time: time,
        patientName: 'W',
        phone: '0',
        status: 'confirmed',
        type: type,
        meetLink: meetLink,
        location: type == AppointmentType.inClinic ? 'Universiti Malaya' : null,
      );

  testWidgets('next appointment: highlight card with weekday date · time, clinic, address and actions',
      (tester) async {
    appointments.clinic = const ClinicSettings(
      name: 'VerdaSense Demo Clinic',
      address: 'Universiti Malaya',
      phone: '+60 3-0000 0000',
      mapsUrl: 'https://maps.app.goo.gl/demo',
    );
    await pumpHome(tester);
    wounds.emit(const []);
    final a = appointmentAt('10:30:00');
    appointments.controller.add([a]);
    await settle(tester);
    final start = appointmentStart(a);
    expect(find.byType(AppointmentCard), findsOneWidget);
    expect(tester.widget<AppointmentCard>(find.byType(AppointmentCard)).variant, AppointmentCardVariant.highlight);
    expect(find.text('Next appointment'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(find.text('${formatWeekdayDate(start)} · ${formatTime(start)}'), findsOneWidget);
    expect(find.text('VerdaSense Demo Clinic, Universiti Malaya'), findsOneWidget);
    expect(_button(NextAppointmentSection.directionsLabel), findsOneWidget);
    expect(_button(NextAppointmentSection.callClinicLabel), findsOneWidget);
    expect(_button(NextAppointmentSection.joinCallLabel), findsNothing);
    expect(_button('View'), findsNothing);
    expect(find.text('Cancel'), findsNothing, reason: 'no Cancel on Home');
  });

  testWidgets('next appointment: video without a link shows the note; no clinic → no clinic line or Call',
      (tester) async {
    await pumpHome(tester);
    wounds.emit(const []);
    appointments.controller.add([appointmentAt('10:30:00', type: AppointmentType.video)]);
    await settle(tester);
    expect(find.text(NextAppointmentSection.noLinkNote), findsOneWidget);
    expect(_button(NextAppointmentSection.joinCallLabel), findsNothing);
    expect(_button(NextAppointmentSection.callClinicLabel), findsNothing);
    expect(find.text('Video call'), findsOneWidget);
  });

  testWidgets('no upcoming appointment: empty card with "Book one"', (tester) async {
    await pumpHome(tester);
    wounds.emit(const []);
    appointments.controller.add(const []);
    await settle(tester);
    expect(find.text(NextAppointmentSection.emptyTitle), findsOneWidget);
    expect(_button(NextAppointmentSection.bookLabel), findsOneWidget);
    expect(find.byType(AppointmentCard), findsNothing);
  });

  testWidgets('no name: greeting only', (tester) async {
    await pumpHome(tester, name: '');
    wounds.emit(const []);
    await settle(tester);
    expect(find.text('Welcome'), findsOneWidget);
    expect(tester.widget<GreetingCard>(find.byType(GreetingCard)).title, 'Welcome');
  });

  for (final returning in [false, true]) {
    testWidgets('no overflow at 360pt, text scale 2.0 (${returning ? 'returning' : 'new'})',
        (tester) async {
      await pumpHome(tester, width: 360, height: 640, textScale: 2.0, clinic: 'Specialist Wound Care Clinic');
      wounds.emit(returning
          ? [
              _check('b.jpg', site: 'Left leg below the knee', at: DateTime(2026, 10, 14), ppc: 10, side: 40),
              _check('a.jpg', site: 'Left leg below the knee', at: DateTime(2026, 10, 7), ppc: 10, side: 50),
              _check('c.jpg', site: 'Head', at: DateTime(2026, 9, 3), ppc: 10),
            ]
          : const []);
      await settle(tester);
      expect(tester.takeException(), isNull);
      // Scroll through everything so off-screen parts are laid out too.
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(NextAppointmentSection), findsOneWidget);
    });
  }

  testWidgets('refresh with wounds showing: no loading view', (tester) async {
    await pumpHome(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10)]);
    await settle(tester);
    home.add(const HomeRefreshRequested());
    await tester.pump();
    await tester.pump();
    expect(find.text('Loading your wounds…'), findsNothing);
    expect(find.byType(WoundSummaryCard), findsOneWidget);
    await settle(tester);
  });

  testWidgets('refresh failure with wounds showing: wounds kept + SnackBar', (tester) async {
    await pumpHome(tester);
    wounds.emit([_check('a.jpg', site: 'Left leg', at: DateTime(2026, 10, 14), ppc: 10)]);
    await settle(tester);
    wounds.fail(Exception('offline'));
    await settle(tester);
    expect(find.byType(WoundSummaryCard), findsOneWidget);
    expect(find.text("Couldn't load your wounds"), findsNothing);
    expect(find.text(kRefreshFailedMessage), findsOneWidget);
  });

  testWidgets('a check with tissue data shows mask area without "approx."', (tester) async {
    await pumpHome(tester);
    wounds.emit([
      WoundImageModel(
        userId: 'u1',
        imageUrl: '',
        originalImageName: 'm.jpg',
        boxes: [BoundingBoxModel(x: 0, y: 0, width: 50, height: 50)],
        createdAt: DateTime(2026, 11, 14),
        woundType: 'Left leg',
        pixelsPerCm: 10,
        tissueComposition: const TissueComposition(
          granulationPercent: 70,
          sloughPercent: 20,
          necroticPercent: 10,
          bestK: 3,
          unclassifiedPixels: 0,
          totalPixels: 1200,
        ),
      ),
    ]);
    await settle(tester);
    expect(find.text('12.0 cm²', findRichText: true), findsOneWidget);
    expect(find.textContaining('approx', findRichText: true), findsNothing);
    expect(find.text(MetricValue.approxCaption), findsNothing);
  });

  group('6b: finished wound card', () {
    WoundImageModel masked(String name, {required DateTime at, String site = 'Left leg', int? pixels, double side = 50}) =>
        WoundImageModel(
          userId: 'u1',
          imageUrl: '',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: at,
          woundType: site,
          pixelsPerCm: 10,
          tissueComposition: pixels == null
              ? null
              : TissueComposition(
                  granulationPercent: 100,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  bestK: 1,
                  unclassifiedPixels: 0,
                  totalPixels: pixels,
                ),
        );

    testWidgets('sparkline: latest run only; "Wound size (n checks)" counts that run', (tester) async {
      await pumpHome(tester);
      wounds.emit([
        masked('d', at: DateTime(2026, 11, 2), pixels: 1100),
        masked('c', at: DateTime(2026, 10, 20), pixels: 1200),
        masked('b', at: DateTime(2026, 10, 7)),
        masked('a', at: DateTime(2026, 9, 30)),
      ]);
      await settle(tester);
      expect(find.text('Wound size (2 checks)'), findsOneWidget, reason: 'the 2 mask checks, not all 4');
      final chart = tester.widget<WoundSizeChart>(find.byType(WoundSizeChart));
      expect(chart.variant, ChartVariant.sparkline);
      expect(chart.shownPoints, hasLength(2));
    });

    testWidgets('sparkline hidden with fewer than 2 points in the latest run', (tester) async {
      await pumpHome(tester);
      wounds.emit([
        masked('b', at: DateTime(2026, 10, 20), pixels: 1200),
        masked('a', at: DateTime(2026, 10, 7)),
      ]);
      await settle(tester);
      expect(find.textContaining('Wound size ('), findsNothing);
    });

    testWidgets('change hidden when the last check used a different method', (tester) async {
      await pumpHome(tester);
      wounds.emit([
        masked('b', at: DateTime(2026, 10, 20), pixels: 1200),
        masked('a', at: DateTime(2026, 10, 7)),
      ]);
      await settle(tester);
      expect(find.byType(AreaDeltaChip), findsNothing);
    });

    testWidgets('trend badge from the rule; MetricValue method from the area source', (tester) async {
      await pumpHome(tester);
      wounds.emit([
        masked('b', at: DateTime(2026, 10, 22), pixels: 800),
        masked('a', at: DateTime(2026, 10, 1), pixels: 1200),
      ]);
      await settle(tester);
      expect(tester.widget<AreaTrendBadge>(find.byType(AreaTrendBadge)).trend, AreaTrend.decreasing);
      expect(tester.widget<MetricValue>(find.byType(MetricValue)).method, AreaMethod.mask);
    });

    testWidgets('one button, read once; the sparkline summary is not read', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpHome(tester);
      wounds.emit([
        masked('b', at: DateTime(2026, 10, 14), side: 40),
        masked('a', at: DateTime(2026, 10, 7), side: 50),
      ]);
      await settle(tester);
      final label = tester.getSemantics(find.byType(WoundSummaryCard)).label;
      expect('Left leg'.allMatches(label), hasLength(1), reason: label);
      expect(label, contains('smaller since 7\u00A0Oct'));
      expect(label, isNot(contains('Wound size chart')));
      expect(find.bySemanticsLabel(RegExp('Wound size chart')), findsNothing);
      handle.dispose();
    });

    testWidgets('tallest case at 360pt, text scale 2.0: no overflow; badge wraps under a long name',
        (tester) async {
      await pumpHome(tester, width: 360, height: 640, textScale: 2.0);
      const longName = 'Left leg below the knee, inner side';
      wounds.emit([
        // Box checks: approx. caption, box change chip, sparkline of 2 points.
        masked('b', at: DateTime(2026, 10, 14), site: longName, side: 40),
        masked('a', at: DateTime(2026, 10, 7), site: longName, side: 50),
        masked('h', at: DateTime(2026, 9, 3), site: 'Head'),
      ]);
      await settle(tester);
      expect(tester.takeException(), isNull);
      // Scroll the page until the first card's caption is on screen.
      for (var i = 0; i < 12 && find.text(MetricValue.approxCaption).evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -150));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      expect(find.text(MetricValue.approxCaption), findsWidgets);
      expect(find.byType(AreaDeltaChip), findsOneWidget);
      expect(find.byType(WoundSizeChart), findsWidgets);
      final nameRect = tester.getRect(find.text(longName));
      final badgeRect = tester.getRect(find.byType(AreaTrendBadge).first);
      expect(badgeRect.top, greaterThanOrEqualTo(nameRect.bottom - 0.5), reason: 'badge wrapped under the name');
      await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('carousel: "View wound details" pinned to the bottom of each card', (tester) async {
    await pumpHome(tester);
    WoundImageModel box(String name, DateTime at, String site, double side) => WoundImageModel(
          userId: 'u1',
          imageUrl: '',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: at,
          woundType: site,
          pixelsPerCm: 10,
        );
    wounds.emit([
      // Tall card: change chip + sparkline. Short card: one check.
      box('b', DateTime(2026, 10, 14), 'Left leg', 40),
      box('a', DateTime(2026, 10, 7), 'Left leg', 50),
      box('h', DateTime(2026, 9, 3), 'Head', 30),
    ]);
    await settle(tester);
    final cards = find.byType(WoundSummaryCard);
    expect(cards, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final card = tester.getRect(cards.at(i));
      final details = tester.getRect(
          find.descendant(of: cards.at(i), matching: find.byKey(WoundSummaryCard.detailsKey)));
      // AppCardPadding.lg = 20 under the link.
      expect(card.bottom - details.bottom, closeTo(20, 0.5), reason: 'card $i');
    }
    expect(tester.getRect(cards.at(0)).height, tester.getRect(cards.at(1)).height,
        reason: 'equal heights in the carousel');
  });

  testWidgets('carousel: a shorter card\'s spare height goes above the graph, not below it',
      (tester) async {
    await pumpHome(tester);
    WoundImageModel check(String name, DateTime at, String site, double side, {int? pixels}) =>
        WoundImageModel(
          userId: 'u1',
          imageUrl: '',
          originalImageName: name,
          boxes: [BoundingBoxModel(x: 0, y: 0, width: side, height: side)],
          createdAt: at,
          woundType: site,
          pixelsPerCm: 10,
          tissueComposition: pixels == null
              ? null
              : TissueComposition(
                  granulationPercent: 100,
                  sloughPercent: 0,
                  necroticPercent: 0,
                  bestK: 1,
                  unclassifiedPixels: 0,
                  totalPixels: pixels,
                ),
        );
    wounds.emit([
      // Mask card (no approx. caption): shorter content.
      check('m2', DateTime(2026, 11, 2), 'Leg', 40, pixels: 900),
      check('m1', DateTime(2026, 10, 20), 'Leg', 40, pixels: 1000),
      // Box card (approx. caption): the tallest, sets the carousel height.
      check('b2', DateTime(2026, 10, 14), 'Head', 40),
      check('b1', DateTime(2026, 10, 7), 'Head', 50),
    ]);
    await settle(tester);
    final legCard = find.ancestor(of: find.text('Leg'), matching: find.byType(WoundSummaryCard));
    final metric = tester.getRect(find.descendant(of: legCard, matching: find.byType(MetricValue)));
    final header = tester.getRect(
        find.descendant(of: legCard, matching: find.byKey(WoundSummaryCard.sparklineHeaderKey)));
    final chart = tester.getRect(find.descendant(of: legCard, matching: find.byType(WoundSizeChart)));
    final link = tester.getRect(find.descendant(of: legCard, matching: find.text(WoundSummaryCard.detailsLabel)));
    // The gap sits between the area and the graph ...
    expect(header.top - metric.bottom, greaterThan(AppSpacing.md + 4));
    // ... while the graph and the link stay close together.
    expect(link.top - chart.bottom, lessThan(AppSpacing.md + AppSpacing.smd + 4));
  });
}
