import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  test('byline: "Dr. name · date", date only, or none', () {
    expect(DoctorNoteCard.bylineFor('Lee', DateTime(2026, 10, 7)), 'Dr. Lee · 7\u00A0Oct\u00A02026');
    expect(DoctorNoteCard.bylineFor(null, DateTime(2026, 10, 7)), '7\u00A0Oct\u00A02026');
    expect(DoctorNoteCard.bylineFor('Lee', null), 'Dr. Lee');
    expect(DoctorNoteCard.bylineFor(null, null), isNull);
    expect(DoctorNoteCard.bylineFor('  ', null), isNull);
  });

  testWidgets('note: title, reviewed chip, body (not italic), byline', (tester) async {
    await pumpComponent(
      tester,
      DoctorNoteCard(noteText: 'Healing well.', doctorName: 'Lee', notedAt: DateTime(2026, 10, 7)),
    );
    expect(find.text(DoctorNoteCard.title), findsOneWidget);
    expect(find.byType(ReviewChip), findsOneWidget);
    expect(tester.widget<Text>(find.text('Healing well.')).style!.fontStyle, isNot(FontStyle.italic));
    expect(find.text('Dr. Lee · 7\u00A0Oct\u00A02026'), findsOneWidget);
    expect(find.text('Show more'), findsNothing, reason: 'short note');
  });

  testWidgets('long note: 6 lines, Show more / Show less', (tester) async {
    final long = List.filled(20, 'Keep the dressing dry and continue daily photos.').join(' ');
    await pumpComponent(
        tester, SingleChildScrollView(child: SizedBox(width: 360, child: DoctorNoteCard(noteText: long))));
    expect(tester.widget<Text>(find.text(long)).maxLines, DoctorNoteCard.collapsedLines);
    await tester.tap(find.text('Show more'));
    await tester.pump();
    expect(tester.widget<Text>(find.text(long)).maxLines, isNull);
    expect(find.text('Show less'), findsOneWidget);
  });
}
