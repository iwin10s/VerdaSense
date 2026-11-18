import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/main.dart' show lockPortraitOnPhones;

void main() {
  late List<Object?> requested;

  setUp(() {
    requested = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') requested.add(call.arguments);
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));

  Future<void> at(WidgetTester tester, Size logical) async {
    tester.view.physicalSize = logical * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await lockPortraitOnPhones();
  }

  testWidgets('phones (shortest side < 600): portrait up only', (tester) async {
    await at(tester, const Size(393, 852));
    expect(requested, [
      ['DeviceOrientation.portraitUp'],
    ]);
  });

  testWidgets('a phone held in landscape at launch is still a phone', (tester) async {
    await at(tester, const Size(852, 393));
    expect(requested, hasLength(1));
  });

  testWidgets('tablets (shortest side ≥ 600): not locked', (tester) async {
    await at(tester, const Size(800, 1280));
    expect(requested, isEmpty);
  });
}
