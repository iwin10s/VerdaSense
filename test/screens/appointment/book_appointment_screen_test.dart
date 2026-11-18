import 'dart:async';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:appointment_repository/appointment_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/appointment/views/book_appointment_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

import 'fake_appointment_repository.dart';

typedef S = BookAppointmentScreen;

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);
Finder _day(int d) => find.byKey(ValueKey('calendar-day-2026-11-$d'));
Finder _slot(String v) => find.byKey(ValueKey('slot-$v'));

const _clinic = ClinicSettings(
  name: 'VerdaSense Demo Clinic',
  address: 'Universiti Malaya, 50603 Kuala Lumpur',
  phone: '+60 3-0000 0000',
);

void main() {
  late FakeAppointmentRepository repo;
  late List<Event> calendarEvents;
  final now = myt(2026, 11, 17, 10);

  setUp(() {
    repo = FakeAppointmentRepository()..slots = {'2026-11-20': ['09:00', '10:00', '14:00']};
    calendarEvents = [];
  });

  Future<void> steps(WidgetTester tester, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Pushes the screen from a host page, so Done popping it can be seen.
  Future<void> pump(
    WidgetTester tester, {
    Appointment? rescheduling,
    String name = 'Pat',
    String phone = '012',
    String email = 'pat@example.com',
    double width = 393,
    double height = 1600,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, height) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      RepositoryProvider<AppointmentRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => BookAppointmentScreen(
                      rescheduling: rescheduling,
                      patientName: name,
                      patientPhone: phone,
                      patientEmail: email,
                      clinic: _clinic,
                      now: () => now,
                      addToCalendar: (e) async {
                        calendarEvents.add(e);
                        return true;
                      },
                    ),
                  )),
                  child: const Text('host'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('host'));
    await steps(tester);
  }

  Future<void> choose(WidgetTester tester, {int day = 20, String time = '14:00'}) async {
    await tester.tap(_day(day));
    await steps(tester);
    await tester.ensureVisible(_slot(time));
    await tester.tap(_slot(time));
    await steps(tester, 2);
  }

  Future<void> confirm(WidgetTester tester, String label) async {
    await tester.ensureVisible(_button(label));
    await tester.tap(_button(label));
    await steps(tester);
  }

  group('back while submitting (decision AV)', () {
    for (final reschedule in [false, true]) {
      testWidgets(reschedule ? 'Reschedule' : 'Book', (tester) async {
        final original = appt('a', DateTime(2026, 11, 20), '10:00:00', type: AppointmentType.video);
        await pump(tester, rescheduling: reschedule ? original : null);
        await choose(tester);
        bool canPop() => tester.widget<PopScope>(find.byType(PopScope).first).canPop;
        expect(canPop(), isTrue, reason: 'back works before confirming');

        repo.submitGate = Completer<void>();
        await confirm(tester, reschedule ? S.confirmNewTimeLabel : S.confirmLabel);
        expect(canPop(), isFalse);
        await tester.binding.handlePopRoute();
        await steps(tester);
        expect(find.byType(BookAppointmentScreen), findsOneWidget, reason: 'system back is refused');

        repo.submitGate!.complete();
        await steps(tester);
        expect(find.text(reschedule ? S.rescheduledTitle : S.bookedTitle), findsOneWidget,
            reason: 'the result dialog is still shown');
        expect(reschedule ? repo.rescheduled : repo.booked, hasLength(1));
      });
    }
  });

  group('Book (8d)', () {
    testWidgets('layout: type, date, time; In clinic first; invite line; confirm needs a time', (tester) async {
      await pump(tester);
      expect(find.widgetWithText(AppTopBar, S.bookTitle), findsOneWidget);
      expect(find.text(S.typeTitle), findsOneWidget);
      expect(find.text(S.dateTitle), findsOneWidget);
      expect(find.text(S.timeTitle), findsOneWidget);
      expect(tester.widget<SelectChip>(find.byKey(const ValueKey('type-in_clinic'))).selected, isTrue);
      expect(tester.widget<SelectChip>(find.byKey(const ValueKey('type-video'))).selected, isFalse);
      expect(find.text(S.inviteLine('pat@example.com')), findsOneWidget);
      expect(find.text('Choose a date to see free times.'), findsOneWidget);
      expect(tester.widget<AppButton>(_button(S.confirmLabel)).onPressed, isNull);
      expect(find.textContaining(S.profileMissing, findRichText: true), findsNothing);

      await choose(tester);
      expect(tester.widget<SelectChip>(_slot('14:00')).selected, isTrue);
      expect(tester.widget<AppButton>(_button(S.confirmLabel)).onPressed, isNotNull);
    });

    testWidgets('only free times are shown', (tester) async {
      await pump(tester);
      await tester.tap(_day(20));
      await steps(tester);
      expect(find.byType(SelectChip), findsNWidgets(2 + 3), reason: '2 type chips + 3 free times');
      expect(_slot('11:00'), findsNothing);
    });

    testWidgets('missing name or phone: banner, and confirm stays off', (tester) async {
      await pump(tester, phone: '');
      expect(find.textContaining(S.profileMissing, findRichText: true), findsOneWidget);
      expect(_button(S.goToProfileLabel), findsNothing, reason: 'no button without a target');
      await choose(tester);
      expect(tester.widget<AppButton>(_button(S.confirmLabel)).onPressed, isNull);
    });

    testWidgets('in clinic, invite sent: Booked dialog with the invite note, no Add to calendar; Done closes',
        (tester) async {
      await pump(tester);
      await choose(tester);
      await confirm(tester, S.confirmLabel);
      expect(repo.booked.single.type, AppointmentType.inClinic);
      expect(find.text(S.bookedTitle), findsOneWidget);
      expect(find.text(S.inClinicLabel), findsWidgets);
      expect(find.textContaining('VerdaSense Demo Clinic, Universiti Malaya'), findsOneWidget);
      expect(find.text(S.invitedNote('pat@example.com')), findsOneWidget);
      expect(_button(S.addToCalendarLabel), findsNothing);

      await tester.tap(_button(S.doneLabel));
      await steps(tester);
      expect(find.byType(BookAppointmentScreen), findsNothing);
      expect(find.text('host'), findsOneWidget);
    });

    testWidgets('video, no invite: "Video call" and Add to calendar', (tester) async {
      repo.inviteSent = false;
      await pump(tester);
      await tester.tap(find.byKey(const ValueKey('type-video')));
      await steps(tester, 1);
      await choose(tester);
      await confirm(tester, S.confirmLabel);
      expect(repo.booked.single.type, AppointmentType.video);
      expect(find.text(S.videoDetail), findsOneWidget);
      expect(find.textContaining("We've sent"), findsNothing);
      await tester.tap(_button(S.addToCalendarLabel));
      await steps(tester, 2);
      expect(calendarEvents.single.title, S.calendarEventTitle);
      expect(calendarEvents.single.location, 'https://meet.google.com/abc-defg-hij');
      expect(calendarEvents.single.endDate.difference(calendarEvents.single.startDate), const Duration(hours: 1));
    });

    testWidgets('slot taken: readable message, time cleared, free times reloaded', (tester) async {
      await pump(tester);
      await choose(tester);
      repo.bookError = const SlotTakenException();
      repo.slots = {'2026-11-20': ['09:00', '10:00']};
      await confirm(tester, S.confirmLabel);
      expect(find.text(S.slotTakenMessage), findsOneWidget);
      expect(_slot('14:00'), findsNothing);
      expect(tester.widget<AppButton>(_button(S.confirmLabel)).onPressed, isNull);
      expect(find.byType(BookAppointmentScreen), findsOneWidget);
    });

    testWidgets('other failure: readable message, never raw text', (tester) async {
      await pump(tester);
      await choose(tester);
      repo.bookError = const AppointmentRequestException('FunctionException(status: 500)', status: 500);
      await confirm(tester, S.confirmLabel);
      expect(find.text(S.bookFailedMessage), findsOneWidget);
      expect(find.textContaining('FunctionException'), findsNothing);
    });

    testWidgets('times failed to load: error view with Try again', (tester) async {
      repo.slotsError = Exception('offline');
      await pump(tester);
      await tester.tap(_day(20));
      await steps(tester);
      expect(find.text("Couldn't load free times"), findsOneWidget);
      repo.slotsError = null;
      await tester.ensureVisible(_button('Try again'));
      await tester.tap(_button('Try again'));
      await steps(tester);
      expect(_slot('14:00'), findsOneWidget);
    });
  });

  group('Reschedule (8e)', () {
    final original = appt('a', DateTime(2026, 11, 20), '10:00:00',
        type: AppointmentType.video, meetLink: 'https://meet.google.com/abc-defg-hij');

    setUp(() => repo.current = [original]);

    testWidgets('fixed type, current time, "Confirm new time", updated-invite line; current slot not offered',
        (tester) async {
      await pump(tester, rescheduling: original);
      expect(find.widgetWithText(AppTopBar, S.rescheduleTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('type-video')), findsNothing, reason: 'type is fixed');
      expect(find.text(S.videoLabel), findsOneWidget);
      expect(find.textContaining('${S.currentlyPrefix}: '), findsOneWidget);
      expect(find.text(S.updatedInviteLine('pat@example.com')), findsOneWidget);
      expect(find.textContaining(S.profileMissing, findRichText: true), findsNothing);
      await tester.tap(_day(20));
      await steps(tester);
      expect(_slot('10:00'), findsNothing, reason: 'the current time');
      expect(_button(S.confirmNewTimeLabel), findsOneWidget);
    });

    testWidgets('success: moved (not booked), "Appointment rescheduled", no Add to calendar; Done closes',
        (tester) async {
      await pump(tester, rescheduling: original);
      await choose(tester);
      await confirm(tester, S.confirmNewTimeLabel);
      expect(repo.rescheduled.single.id, 'a');
      expect(repo.booked, isEmpty);
      expect(find.text(S.rescheduledTitle), findsOneWidget);
      expect(_button(S.addToCalendarLabel), findsNothing);
      await tester.tap(_button(S.doneLabel));
      await steps(tester);
      expect(find.byType(BookAppointmentScreen), findsNothing);
    });

    testWidgets('slot taken keeps the original and says so', (tester) async {
      await pump(tester, rescheduling: original);
      await choose(tester);
      repo.rescheduleError = const SlotTakenException();
      await confirm(tester, S.confirmNewTimeLabel);
      expect(find.textContaining('That time was just taken. Your appointment is still on'), findsOneWidget);
      expect(repo.rescheduled, isEmpty);
      expect(repo.current.single, original);
      expect(find.byType(BookAppointmentScreen), findsOneWidget);
    });

    testWidgets('other failure: "Couldn\'t move the appointment."', (tester) async {
      await pump(tester, rescheduling: original);
      await choose(tester);
      repo.rescheduleError = const AppointmentRequestException('boom');
      await confirm(tester, S.confirmNewTimeLabel);
      expect(find.text(S.rescheduleFailedMessage), findsOneWidget);
    });
  });

  for (final width in [320.0, 360.0]) {
    testWidgets('Book: no overflow at ${width.toInt()}pt, text scale 2.0, with times', (tester) async {
      await pump(tester, width: width, height: 800, textScale: 2);
      await tester.ensureVisible(_day(20));
      await tester.tap(_day(20));
      await steps(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(_slot('14:00'));
      await tester.tap(_slot('14:00'));
      await steps(tester, 2);
      await confirm(tester, S.confirmLabel);
      expect(find.text(S.bookedTitle), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Booked dialog too');
    });

    testWidgets('Reschedule: no overflow at ${width.toInt()}pt, text scale 2.0', (tester) async {
      await pump(tester,
          rescheduling: appt('a', DateTime(2026, 11, 20), '10:00:00'), width: width, height: 800, textScale: 2);
      await tester.ensureVisible(_day(20));
      await tester.tap(_day(20));
      await steps(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
