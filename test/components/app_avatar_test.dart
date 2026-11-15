import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';

import 'test_harness.dart';

void main() {
  testWidgets('initials from the name; sizes 40 / 80', (tester) async {
    await pumpComponent(tester, const AppAvatar(name: 'Muhammad bin Ali'));
    expect(find.text('MA'), findsOneWidget);
    expect(tester.getSize(find.byType(AppAvatar)), const Size(40, 40));

    await pumpComponent(tester, const AppAvatar(name: 'Wing Teng', size: AvatarSize.lg));
    expect(find.text('WT'), findsOneWidget);
    expect(tester.getSize(find.byType(AppAvatar)), const Size(80, 80));
  });

  testWidgets('no name → person icon, never an empty circle', (tester) async {
    for (final name in [null, '', '  ']) {
      await pumpComponent(tester, AppAvatar(name: name));
      expect(find.byIcon(Icons.person), findsOneWidget, reason: '"$name"');
    }
  });

  testWidgets('a photo that fails falls back to initials', (tester) async {
    await pumpComponent(
      tester,
      const AppAvatar(name: 'Tan Mei Ling', image: NetworkImage('https://invalid.example/x.jpg')),
    );
    await tester.pumpAndSettle();
    expect(find.text('TM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the image provider is used as given (no path-based cache key)', (tester) async {
    const provider = AssetImage('assets/icon/healingVision_icon.png');
    await pumpComponent(tester, const AppAvatar(name: 'Pat', image: provider));
    expect(tester.widget<Image>(find.byType(Image)).image, same(provider),
        reason: 'profile photos are upserted to a fixed path; the screen owns any cache key '
            'and must include an update timestamp (decision AG)');
  });

  testWidgets('tappable avatar: 48px tap area, label, callback', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pumpComponent(
      tester,
      AppAvatar(name: 'Wing Teng', onTap: () => taps++, semanticLabel: 'Profile'),
    );
    final size = tester.getSize(find.byType(AppAvatar));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    await tester.tap(find.bySemanticsLabel('Profile'));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('lg camera badge: labelled, 48px target, fires onChangePhoto', (tester) async {
    final handle = tester.ensureSemantics();
    var changes = 0;
    await pumpComponent(
      tester,
      AppAvatar(name: 'Wing Teng', size: AvatarSize.lg, onChangePhoto: () => changes++),
    );
    final badge = find.bySemanticsLabel(AppAvatar.changePhotoLabel);
    expect(badge, findsOneWidget);
    expect(tester.getSize(badge).width, greaterThanOrEqualTo(48));
    await tester.tap(badge);
    expect(changes, 1);
    handle.dispose();
  });

  testWidgets('sm has no badge even with onChangePhoto', (tester) async {
    await pumpComponent(tester, AppAvatar(name: 'Pat', onChangePhoto: () {}));
    expect(find.byIcon(Icons.photo_camera), findsNothing);
  });
}
