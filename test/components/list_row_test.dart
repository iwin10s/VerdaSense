import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';

import 'test_harness.dart';

void main() {
  testWidgets('chevron shows by default when tappable; not for static rows', (tester) async {
    await pumpComponent(tester, ListRow(title: 'Clinic', onTap: () {}));
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await pumpComponent(tester, const ListRow(title: 'Phone', value: '+60 12-345 6789'));
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    await pumpComponent(tester, ListRow(title: 'X', onTap: () {}, showChevron: false));
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('min height 52; tap fires; disabled ignores taps', (tester) async {
    var taps = 0;
    await pumpComponent(tester, ListRow(title: 'Clinic', onTap: () => taps++));
    expect(tester.getSize(find.byType(ListRow)).height, greaterThanOrEqualTo(52));
    await tester.tap(find.byType(ListRow));
    expect(taps, 1);

    await pumpComponent(tester, ListRow(title: 'Clinic', onTap: () => taps++, enabled: false));
    await tester.tap(find.byType(ListRow));
    expect(taps, 1);
    expect(tester.widget<Text>(find.text('Clinic')).style!.color, AppColors.textDisabled);
  });

  testWidgets('destructive: danger title and leading icon', (tester) async {
    await pumpComponent(
      tester,
      ListRow(leading: const Icon(Icons.logout), title: 'Sign out', destructive: true, onTap: () {}),
    );
    expect(tester.widget<Text>(find.text('Sign out')).style!.color, AppColors.danger);
    final iconColor = IconTheme.of(tester.element(find.byIcon(Icons.logout))).color;
    expect(iconColor, AppColors.danger);
  });

  testWidgets('value sits on the right normally and moves under the title at large text',
      (tester) async {
    const row = ListRow(title: 'Phone', value: '+60 12-345 6789');
    await pumpComponent(tester, const SizedBox(width: 360, child: row));
    final title = tester.getRect(find.text('Phone'));
    var value = tester.getRect(find.text('+60 12-345 6789'));
    expect(value.left, greaterThan(title.right));

    await pumpComponent(tester, const SizedBox(width: 360, child: row), width: 360, textScale: 2.0);
    final title2 = tester.getRect(find.text('Phone'));
    value = tester.getRect(find.text('+60 12-345 6789'));
    expect(value.top, greaterThanOrEqualTo(title2.bottom), reason: 'under the title');
    expect(tester.takeException(), isNull);
  });

  testWidgets('long title and subtitle wrap to 2 lines without overflow at text scale 2.0',
      (tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 360,
        child: ListRow(
          leading: IconTile(icon: Icons.photo_camera, size: IconTileSize.lg),
          title: 'Hospital Sultanah Bahiyah Specialist Wound Care and Diabetic Foot Clinic',
          subtitle: 'Jalan Langgar, 05460 Alor Setar, Kedah, Malaysia',
          value: '+60 4-740 6233 ext. 1234',
        ),
      ),
      width: 360,
      textScale: 2.0,
    );
    expect(tester.takeException(), isNull);
    expect(tester.widget<Text>(find.textContaining('Hospital')).maxLines, 2);
  });

  testWidgets('ListRowGroup: one card, a divider between rows', (tester) async {
    await pumpComponent(
      tester,
      const ListRowGroup(children: [
        ListRow(title: 'Phone'),
        ListRow(title: 'Date of birth'),
        ListRow(title: 'Clinic'),
      ]),
    );
    expect(find.byType(AppCard), findsOneWidget);
    expect(find.byType(Divider), findsNWidgets(2));
  });
}
