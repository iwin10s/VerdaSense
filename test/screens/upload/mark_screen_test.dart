import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/analysing_screen.dart';
import 'package:verdasense/screens/upload/views/bounding_box_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

import '../../support/fake_wound_repository.dart';

void main() {
  testWidgets('Mark: step subtitle; two quick taps open one Analyse, one analysis', (tester) async {
    tester.view.physicalSize = const Size(393, 852) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final repo = FakeWoundRepository();
    final bloc = UploadBloc(woundRepository: repo)..add(UploadImageCaptured(File('test/fixtures/plain_400x300.jpg')));
    // Not awaited: the save in progress decodes the photo, which never
    // finishes under the test clock (that keeps it "saving" on purpose).
    addTearDown(() {
      bloc.close();
      repo.close();
    });
    final statuses = <UploadStatus>[];
    final sub = bloc.stream.listen((s) => statuses.add(s.status));
    addTearDown(sub.cancel);

    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: MaterialApp(theme: AppTheme.light(), home: BoundingBoxScreen(onAnalysisRequested: () {})),
    ));
    await tester.pump();
    expect(find.text(BoundingBoxScreen.title), findsOneWidget);
    expect(find.text(BoundingBoxScreen.stepSubtitle), findsOneWidget);
    AppButton submit() => tester.widget<AppButton>(find.byKey(BoundingBoxScreen.submitKey));
    expect(submit().label, BoundingBoxScreen.drawPrompt);
    expect(submit().onPressed, isNull, reason: 'nothing to analyse yet');

    // Draw one box (a finger-like drag).
    final area = tester.getRect(find.byKey(BoundingBoxScreen.canvasKey));
    final from = area.center - const Offset(60, 50);
    final to = area.center + const Offset(70, 40);
    final g = await tester.startGesture(from);
    for (var i = 1; i <= 30; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 30)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump();
    expect(submit().label, BoundingBoxScreen.analyseLabel(1));

    // Two quick taps: one Analyse screen, one analysis.
    await tester.tap(find.byKey(BoundingBoxScreen.submitKey));
    await tester.tap(find.byKey(BoundingBoxScreen.submitKey), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AnalysingScreen), findsOneWidget);
    expect(statuses.where((s) => s == UploadStatus.saving), isNotEmpty);
    expect(bloc.state.status, UploadStatus.saving);
    // Analyse blocks back while analysing.
    expect(tester.widget<PopScope>(find.byType(PopScope).last).canPop, isFalse);
  });
}
