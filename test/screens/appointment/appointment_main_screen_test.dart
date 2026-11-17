import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/appointment_time.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_bloc.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_event.dart';
import 'package:verdasense/screens/appointment/views/appointment_main_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

import 'fake_appointment_repository.dart';

typedef S = AppointmentMainScreen;

/// AppButton draws its label with Text.rich, so match on the label.
Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);

const _clinic = ClinicSettings(
  name: 'VerdaSense Demo Clinic',
  address: 'Universiti Malaya, 50603 Kuala Lumpur',
  phone: '+60 3-0000 0000',
  mapsUrl: 'https://maps.app.goo.gl/demo',
);

void main() {
  late FakeAppointmentRepository repo;
  late AppointmentBloc bloc;
  late List<Uri> opened;
  late int bookTaps;
  late List<String> rescheduleTaps;

  setUp(() {
    repo = FakeAppointmentRepository()..clinic = _clinic;
    opened = [];
    bookTaps = 0;
    rescheduleTaps = [];
  });
  tearDown(() => bloc.close());

  // The bloc's streams need real async time (the widget test clock is fake).
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(
    WidgetTester tester, {
    required DateTime now,
    double width = 393,
    double height = 1400,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    bloc = AppointmentBloc(appointmentRepository: repo)..add(const AppointmentFetchRequested());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: BlocProvider.value(
            value: bloc,
            child: AppointmentMainScreen(
              now: () => now,
              onBook: () => bookTaps++,
              onReschedule: (a) => rescheduleTaps.add(a.id),
              openLink: (uri) async {
                opened.add(uri);
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> showPast(WidgetTester tester) async {
    await tester.tap(find.text(S.pastLabel));
    await tester.pump();
  }

  String shortLine(Appointment a) => '${formatWeekdayShort(appointmentStart(a))} · ${formatTime(appointmentStart(a))}';

  final now = myt(2026, 11, 20, 9);

  testWidgets('Upcoming / Past tabs; emergency banner on both', (tester) async {
    repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
    await pump(tester, now: now);
    expect(find.byType(SegmentedControl), findsOneWidget);
    expect(find.textContaining(S.emergencyTitle, findRichText: true), findsOneWidget);
    expect(find.byType(AppointmentCard), findsOneWidget);
    await showPast(tester);
    expect(find.byType(InfoBanner), findsOneWidget, reason: 'banner on Past too');
    expect(find.text(S.emptyPastTitle), findsOneWidget);
  });

  testWidgets('in clinic: short line, clinic, address, Directions (maps link), Call clinic, Cancel', (tester) async {
    final a = appt('a', DateTime(2026, 11, 25), '10:00:00', location: 'Universiti Malaya, 50603 Kuala Lumpur');
    repo.current = [a];
    await pump(tester, now: now);
    expect(find.text(shortLine(a)), findsOneWidget);
    expect(find.text('VerdaSense Demo Clinic'), findsOneWidget);
    expect(find.text('In clinic · Universiti Malaya, 50603 Kuala Lumpur'), findsOneWidget);
    expect(find.text('Booked'), findsOneWidget);
    expect(_button(S.joinCallLabel), findsNothing);

    await tester.tap(_button(S.directionsLabel));
    await tester.tap(_button(S.callClinicLabel));
    await tester.pump();
    expect(opened, [Uri.parse('https://maps.app.goo.gl/demo'), Uri(scheme: 'tel', path: '+60300000000')]);
    expect(_button(S.cancelLabel), findsOneWidget);
  });

  testWidgets('Directions falls back to a maps search; hidden with no address; no phone → no Call clinic',
      (tester) async {
    repo.clinic = const ClinicSettings(name: 'Demo', address: 'Universiti Malaya');
    repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
    await pump(tester, now: now);
    expect(_button(S.callClinicLabel), findsNothing);
    await tester.tap(_button(S.directionsLabel));
    await tester.pump();
    expect(opened.single.host, 'www.google.com');
    expect(opened.single.queryParameters['query'], 'Universiti Malaya');
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => bloc.close());

    repo.clinic = null;
    await pump(tester, now: now);
    expect(_button(S.directionsLabel), findsNothing);
    expect(_button(S.callClinicLabel), findsNothing);
    expect(find.text('VerdaSense Demo Clinic'), findsNothing, reason: 'clinic line hidden');
    expect(_button(S.cancelLabel), findsOneWidget);
  });

  testWidgets('video: Join call opens the Meet link; without a link the note shows instead', (tester) async {
    repo.current = [
      appt('v1', DateTime(2026, 11, 25), '10:00:00', type: AppointmentType.video, meetLink: 'https://meet.google.com/abc-defg-hij'),
      appt('v2', DateTime(2026, 11, 26), '10:00:00', type: AppointmentType.video),
    ];
    await pump(tester, now: now);
    expect(_button(S.joinCallLabel), findsOneWidget);
    expect(_button(S.directionsLabel), findsNothing, reason: 'video calls have no Directions');
    expect(find.text(S.noLinkNote), findsOneWidget);
    await tester.tap(_button(S.joinCallLabel));
    await tester.pump();
    expect(opened, [Uri.parse('https://meet.google.com/abc-defg-hij')]);
  });

  testWidgets('10:00 appointment at 10:30: Upcoming, Today, Join call kept', (tester) async {
    repo.current = [
      appt('v', DateTime(2026, 11, 20), '10:00:00', type: AppointmentType.video, meetLink: 'https://meet.google.com/x'),
    ];
    await pump(tester, now: myt(2026, 11, 20, 10, 30));
    expect(find.text('Today'), findsOneWidget);
    expect(_button(S.joinCallLabel), findsOneWidget);
  });

  testWidgets('10:00 appointment at 11:00: Past, "Past" chip, no actions, never "Completed"', (tester) async {
    repo.current = [
      appt('v', DateTime(2026, 11, 20), '10:00:00', type: AppointmentType.video, meetLink: 'https://meet.google.com/x'),
      appt('c', DateTime(2026, 11, 1), '10:00:00', status: 'completed'),
    ];
    await pump(tester, now: myt(2026, 11, 20, 11));
    expect(find.text(S.emptyUpcomingTitle), findsOneWidget);
    await showPast(tester);
    expect(find.text('Past'), findsNWidgets(3), reason: 'tab label + two chips');
    expect(find.text('Completed'), findsNothing);
    expect(_button(S.joinCallLabel), findsNothing);
    expect(_button(S.cancelLabel), findsNothing);
  });

  testWidgets('Past: cancelled (even future) included, newest first', (tester) async {
    final old = appt('old', DateTime(2026, 10, 1), '09:00:00');
    final cancelled = appt('cancelled', DateTime(2026, 12, 1), '09:00:00', status: 'cancelled');
    repo.current = [old, cancelled];
    await pump(tester, now: now);
    await showPast(tester);
    final cards = tester.widgetList<AppointmentCard>(find.byType(AppointmentCard)).toList();
    expect(cards.map((c) => c.status), [AppointmentCardStatus.cancelled, AppointmentCardStatus.past]);
  });

  testWidgets('cancel: approved copy; Keep does nothing; confirm cancels, says so and reloads', (tester) async {
    repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
    await pump(tester, now: now);

    await tester.tap(_button(S.cancelLabel));
    await tester.pumpAndSettle();
    expect(find.text(S.cancelTitle), findsOneWidget);
    expect(find.text(S.cancelMessage), findsOneWidget);
    expect(_button(S.cancelConfirmLabel), findsOneWidget);
    await tester.tap(_button(S.cancelKeepLabel));
    await tester.pumpAndSettle();
    expect(repo.cancelled, isEmpty);

    await tester.tap(_button(S.cancelLabel));
    await tester.pumpAndSettle();
    await tester.tap(_button(S.cancelConfirmLabel));
    await settle(tester);
    expect(repo.cancelled, ['a']);
    expect(find.text(S.cancelledMessage), findsOneWidget);
    expect(repo.subscriptions, 2, reason: 'reloaded after the cancel');
    expect(find.text(S.emptyUpcomingTitle), findsOneWidget);
    await showPast(tester);
    expect(find.text('Cancelled'), findsOneWidget);
  });

  testWidgets('cancel failure: readable SnackBar, list kept, no raw error', (tester) async {
    repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
    repo.cancelError = const AppointmentRequestException('Database error: boom', status: 500);
    await pump(tester, now: now);
    await tester.tap(_button(S.cancelLabel));
    await tester.pumpAndSettle();
    await tester.tap(_button(S.cancelConfirmLabel));
    await settle(tester);
    expect(find.text(S.cancelFailedMessage), findsOneWidget);
    expect(find.byType(AppointmentCard), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.textContaining('boom'), findsNothing);
  });

  testWidgets('load failure: readable error view; Try again re-subscribes', (tester) async {
    repo.loadError = Exception('socket closed');
    await pump(tester, now: now);
    expect(find.text(S.loadFailedTitle), findsOneWidget);
    expect(find.textContaining('socket'), findsNothing);
    repo.loadError = null;
    repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
    await tester.tap(_button(S.tryAgainLabel));
    await settle(tester);
    expect(find.byType(AppointmentCard), findsOneWidget);
  });

  testWidgets('empty Upcoming: "Book" calls onBook', (tester) async {
    await pump(tester, now: now);
    expect(find.text(S.emptyUpcomingTitle), findsOneWidget);
    expect(find.text(S.emptyUpcomingMessage), findsOneWidget);
    await tester.tap(_button(S.bookLabel));
    expect(bookTaps, 1);
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('no overflow at ${width.toInt()}pt, text scale 2.0, both tabs', (tester) async {
      repo.current = [
        appt('a', DateTime(2026, 11, 25), '10:00:00', location: 'Universiti Malaya, 50603 Kuala Lumpur, Wilayah Persekutuan Kuala Lumpur'),
        appt('v', DateTime(2026, 11, 26), '10:00:00', type: AppointmentType.video, meetLink: 'https://meet.google.com/x'),
        appt('p', DateTime(2026, 11, 1), '10:00:00'),
      ];
      await pump(tester, now: now, width: width, height: 568, textScale: 2.0);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await showPast(tester);
      expect(tester.takeException(), isNull);
    });
  }

  group('Reschedule action (8e)', () {
    testWidgets('on upcoming cards before Cancel; opens Reschedule for that appointment', (tester) async {
      repo.current = [appt('a', DateTime(2026, 11, 25), '10:00:00')];
      await pump(tester, now: now);
      final labels = [
        for (final b in tester.widgetList<AppButton>(
            find.descendant(of: find.byType(AppointmentCard), matching: find.byType(AppButton))))
          b.label,
      ];
      expect(labels, [S.directionsLabel, S.callClinicLabel, S.rescheduleLabel, S.cancelLabel]);
      await tester.tap(_button(S.rescheduleLabel));
      await tester.pump();
      expect(rescheduleTaps, ['a']);
    });

    testWidgets('hidden once started (still Upcoming), with no calendar event, and on Past', (tester) async {
      repo.current = [
        appt('started', DateTime(2026, 11, 20), '09:00:00'),
        appt('no-event', DateTime(2026, 11, 25), '10:00:00', googleEventId: null),
      ];
      await pump(tester, now: myt(2026, 11, 20, 9, 30));
      expect(find.byType(AppointmentCard), findsNWidgets(2));
      expect(_button(S.rescheduleLabel), findsNothing);
      expect(_button(S.cancelLabel), findsNWidgets(2));
    });
  });
}
