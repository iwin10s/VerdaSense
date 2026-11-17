import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

final DateTime _start = DateTime(2026, 10, 23, 10, 30);

/// The list card's short line: "Fri · 10:30 AM" (decision AQ).
final String _shortLine = 'Fri · ${formatTime(_start)}';

AppointmentCard _card({
  AppointmentCardVariant variant = AppointmentCardVariant.list,
  AppointmentCardStatus status = AppointmentCardStatus.booked,
  AppointmentCardType type = AppointmentCardType.inClinic,
  String? clinicName = 'Wound Care Clinic',
  String? location,
  String? note,
  Widget? actions,
}) =>
    AppointmentCard(
      variant: variant,
      start: _start,
      status: status,
      type: type,
      clinicName: clinicName,
      location: location,
      note: note,
      actions: actions,
    );

void main() {
  group('list', () {
    testWidgets('date badge, short weekday · time, clinic, type, status', (tester) async {
      await pumpComponent(tester, _card());
      expect(find.text('23'), findsOneWidget);
      expect(find.text('OCT'), findsOneWidget);
      expect(find.text(_shortLine), findsOneWidget);
      expect(find.text('Wound Care Clinic'), findsOneWidget);
      expect(find.text('In clinic'), findsOneWidget);
      expect(find.text('Booked'), findsOneWidget);
    });

    testWidgets('every status and type is a label with an icon (not colour alone)', (tester) async {
      for (final s in AppointmentCardStatus.values) {
        for (final t in AppointmentCardType.values) {
          await pumpComponent(tester, _card(status: s, type: t));
          final (statusLabel, statusIcon, _) = AppointmentCard.statusLook(s);
          final (typeLabel, typeIcon) = AppointmentCard.typeLook(t);
          expect(find.text(statusLabel), findsOneWidget, reason: '$s');
          expect(find.byIcon(statusIcon), findsOneWidget, reason: '$s');
          expect(find.text(typeLabel), findsOneWidget, reason: '$t');
          expect(find.byIcon(typeIcon), findsOneWidget, reason: '$t');
        }
      }
    });

    testWidgets('the short line is "Fri · 10:30 AM"', (tester) async {
      expect(_shortLine, 'Fri · 10:30\u00A0AM');
    });

    testWidgets('in clinic: "In clinic · <address>"; video: never an address', (tester) async {
      await pumpComponent(tester, _card(location: 'Universiti Malaya'));
      expect(find.text('In clinic · Universiti Malaya'), findsOneWidget);
      await pumpComponent(tester, _card(type: AppointmentCardType.video, location: 'Universiti Malaya'));
      expect(find.text('Video call'), findsOneWidget);
      expect(find.textContaining('Universiti Malaya'), findsNothing);
    });

    testWidgets('ended appointments read "Past"; "Completed" never appears (decision AQ)', (tester) async {
      await pumpComponent(tester, _card(status: AppointmentCardStatus.past));
      expect(find.text('Past'), findsOneWidget);
      expect(find.byIcon(Icons.history), findsOneWidget);
      expect(find.text('Completed'), findsNothing);
      expect(
        AppointmentCardStatus.values.map((s) => AppointmentCard.statusLook(s).$1),
        isNot(contains('Completed')),
      );
    });

    testWidgets('status chip is outlined', (tester) async {
      await pumpComponent(tester, _card());
      expect(tester.widget<StatusChip>(find.byType(StatusChip)).outlined, isTrue);
    });

    testWidgets('no clinic name: line hidden (no "Clinic" fallback)', (tester) async {
      await pumpComponent(tester, _card(clinicName: null));
      expect(find.text('Clinic'), findsNothing);
      await pumpComponent(tester, _card(clinicName: '  '));
      expect(find.text('  '), findsNothing);
    });

    testWidgets('note line for a video call without a link', (tester) async {
      await pumpComponent(
        tester,
        _card(type: AppointmentCardType.video, note: 'The link is in your calendar invite.'),
      );
      expect(find.text('The link is in your calendar invite.'), findsOneWidget);
    });

    testWidgets('actions under a divider; hidden when null', (tester) async {
      await pumpComponent(tester, _card());
      expect(find.byType(Divider), findsNothing);
      await pumpComponent(
        tester,
        _card(actions: AppButton(label: 'Cancel', variant: AppButtonVariant.text, onPressed: () {})),
      );
      expect(find.byType(Divider), findsOneWidget);
      expect(find.widgetWithText(AppButton, 'Cancel'), findsOneWidget);
    });

    testWidgets('details are one screen-reader node; actions stay separate buttons', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpComponent(
        tester,
        _card(
          type: AppointmentCardType.video,
          actions: AppButton(label: 'Join call', variant: AppButtonVariant.text, onPressed: () {}),
        ),
      );
      expect(
        find.bySemanticsLabel('Friday 23 Oct 2026, 10:30 AM, Wound Care Clinic, Video call, Booked'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Join call'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('status chip beside at normal text, under at large text', (tester) async {
      await pumpComponent(tester, _card());
      final timeRow = tester.getRect(find.text(_shortLine));
      final chip = tester.getRect(find.byType(StatusChip));
      expect(chip.top, lessThan(timeRow.bottom), reason: 'beside');

      await pumpComponent(tester, _card(), textScale: 2.0);
      final timeRow2 = tester.getRect(find.text(_shortLine));
      final chip2 = tester.getRect(find.byType(StatusChip));
      expect(chip2.top, greaterThan(timeRow2.bottom), reason: 'under');
    });

    testWidgets('no overflow at 360px, text scale 2.0, long clinic name, 4 actions', (tester) async {
      await pumpComponent(
        tester,
        _card(
          clinicName: 'Wound Care Clinic, Hospital Sultanah Aminah Johor Bahru (Outpatient Pavilion)',
          actions: Wrap(children: [
            for (final l in ['Directions', 'Reschedule', 'Call clinic', 'Cancel'])
              AppButton(
                label: l,
                variant: AppButtonVariant.text,
                size: AppButtonSize.compact,
                expand: false,
                onPressed: () {},
              ),
          ]),
        ),
        width: 360,
        height: 1600,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('highlight', () {
    testWidgets('title, weekday date · time, clinic + address for in clinic', (tester) async {
      await pumpComponent(
        tester,
        _card(variant: AppointmentCardVariant.highlight, location: 'Outpatient Pavilion, Suite 204'),
      );
      expect(find.text(AppointmentCard.highlightTitle), findsOneWidget);
      expect(find.text('Fri,\u00A023\u00A0Oct\u00A02026 · 10:30\u00A0AM'), findsOneWidget);
      expect(find.text('Wound Care Clinic, Outpatient Pavilion, Suite 204'), findsOneWidget);
    });

    testWidgets('video call: "Video call · clinic", no address', (tester) async {
      await pumpComponent(
        tester,
        _card(variant: AppointmentCardVariant.highlight, type: AppointmentCardType.video, location: 'Suite 204'),
      );
      expect(find.text('Video call · Wound Care Clinic'), findsOneWidget);
      expect(find.textContaining('Suite 204'), findsNothing);
    });

    testWidgets('no clinic or address: falls back to the type label', (tester) async {
      await pumpComponent(tester, _card(variant: AppointmentCardVariant.highlight, clinicName: null));
      expect(find.text('In clinic'), findsOneWidget);
    });

    testWidgets('no overflow at 360px, text scale 2.0', (tester) async {
      await pumpComponent(
        tester,
        _card(
          variant: AppointmentCardVariant.highlight,
          clinicName: 'Wound Care Clinic, Hospital Sultanah Aminah Johor Bahru',
          location: 'Outpatient Pavilion, Suite 204, Jalan Persiaran Abu Bakar Sultan',
        ),
        width: 360,
        height: 1600,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
