import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/capture_screen.dart';
import 'package:verdasense/screens/upload/views/upload_main_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

import '../../support/fake_wound_repository.dart';

typedef S = UploadMainScreen;

Finder _button(String label) => find.byWidgetPredicate((w) => w is AppButton && w.label == label);
Finder _chip() => find.byKey(const ValueKey('upload-which-wound'));

void main() {
  late FakeWoundRepository repo;
  late UploadBloc bloc;

  setUp(() => repo = FakeWoundRepository());
  tearDown(() async {
    await bloc.close();
    await repo.close();
  });

  Future<void> steps(WidgetTester tester, [int n = 4]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> pump(
    WidgetTester tester, {
    List<String> categories = const ['Leg'],
    PickGalleryPhoto? pick,
    double width = 393,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 852) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    repo.categories = categories;
    bloc = UploadBloc(woundRepository: repo)..add(const UploadCategoriesFetchRequested());
    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: UploadMainScreen(pickGalleryPhoto: pick ?? () async => null)),
      ),
    ));
    await steps(tester);
  }

  testWidgets('Step 1 of 4: header, which wound (first one chosen), camera / gallery, tips', (tester) async {
    await pump(tester);
    expect(find.text('STEP 1 OF 4'), findsOneWidget);
    expect(find.text(S.whichWoundTitle), findsOneWidget);
    expect(tester.widget<SelectChip>(_chip()).label, 'Leg');
    expect(find.text(S.cameraTitle), findsOneWidget);
    expect(find.text(S.galleryTitle), findsOneWidget);
    expect(find.text(S.tipsTitle), findsOneWidget);
    expect(find.textContaining('ruler or an object of known length'), findsOneWidget);
    for (final gone in ['card', 'Clinical', 'Verified']) {
      expect(find.textContaining(gone), findsNothing, reason: 'no unsupported claim: $gone');
    }
  });

  testWidgets('no wounds yet: "Unnamed wound" (what gets saved)', (tester) async {
    await pump(tester, categories: const []);
    expect(tester.widget<SelectChip>(_chip()).label, 'Unnamed wound');
    expect(bloc.state.woundType, isNull);
  });

  testWidgets('choosing a wound from the sheet', (tester) async {
    await pump(tester, categories: const ['Arm', 'Leg']);
    await tester.tap(_chip());
    await steps(tester);
    expect(find.text(S.whichWoundSheetTitle), findsOneWidget);
    expect(find.text(S.addWoundLabel), findsOneWidget);
    await tester.tap(find.text('Leg').last);
    await steps(tester);
    expect(bloc.state.woundType, 'Leg');
    expect(tester.widget<SelectChip>(_chip()).label, 'Leg');
  });

  testWidgets('adding a wound: name required; added and chosen', (tester) async {
    await pump(tester);
    await tester.tap(_chip());
    await steps(tester);
    await tester.tap(find.text(S.addWoundLabel));
    await steps(tester);
    expect(find.text(S.addWoundTitle), findsOneWidget);
    await tester.tap(_button(S.addLabel));
    await tester.pump();
    expect(find.text(S.addWoundError), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '  Left arm ');
    await tester.tap(_button(S.addLabel));
    await steps(tester);
    expect(bloc.state.woundType, 'Left arm');
    expect(bloc.state.categories, contains('Left arm'));
    expect(tester.widget<SelectChip>(_chip()).label, 'Left arm');
  });

  testWidgets('gallery: a picker failure is readable; cancelling stays on Step 1', (tester) async {
    await pump(tester, pick: () async => throw Exception('PlatformException(photo_access_denied)'));
    await tester.tap(find.text(S.galleryTitle));
    await steps(tester);
    expect(find.text(S.galleryFailed), findsOneWidget);
    expect(find.textContaining('PlatformException'), findsNothing);
    expect(bloc.state.imageFile, isNull);
  });

  testWidgets('no overflow at 360pt, text scale 2.0', (tester) async {
    await pump(tester, width: 360, textScale: 2);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Capture: a camera that can\'t start shows a readable error with Go back', (tester) async {
    tester.view.physicalSize = const Size(393, 852) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    bloc = UploadBloc(woundRepository: repo);
    // No camera plugin in tests: availableCameras() throws, as without access.
    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: MaterialApp(theme: AppTheme.light(), home: CaptureScreen(onAnalysisRequested: () {})),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await steps(tester);
    expect(find.text(CaptureScreen.cameraFailedTitle), findsOneWidget);
    expect(_button(CaptureScreen.backLabel), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing, reason: 'not stuck loading');
  });
}
