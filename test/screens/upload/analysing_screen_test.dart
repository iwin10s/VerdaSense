import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/shared/area_mapping.dart' show kAiMeasuredCaption;
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/analysing_screen.dart';
import 'package:verdasense/screens/upload/widgets/processing_step_list.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

import '../../support/fake_wound_repository.dart';

/// UploadBloc whose events are recorded, not handled; the test sets states.
class _StubBloc extends UploadBloc {
  _StubBloc() : super(woundRepository: FakeWoundRepository());

  final events = <UploadEvent>[];

  @override
  void add(UploadEvent event) => events.add(event);

  void set(UploadState s) => emit(s);
}

const _boxes = [Rect.fromLTRB(10, 10, 100, 100)];

UploadState _saving(UploadPhase phase) =>
    const UploadState.initial().copyWith(status: UploadStatus.saving, phase: () => phase);

UploadState _error(UploadFailure f) =>
    const UploadState.initial().copyWith(status: UploadStatus.error, failure: () => f);

void main() {
  late _StubBloc bloc;
  late int successCalls;

  setUp(() {
    bloc = _StubBloc();
    successCalls = 0;
  });
  tearDown(() => bloc.close());

  /// Home with a button that opens Analyse (so there's a route to go back to).
  Future<void> open(WidgetTester tester, {double? redrawnScale, Size size = const Size(393, 852), double text = 1}) async {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => AnalysingScreen.open(
              context,
              bloc,
              boxes: redrawnScale == null ? _boxes : null,
              redrawnScale: redrawnScale,
              onAnalysisRequested: () => successCalls++,
            ),
            child: const Text('home'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('home'));
    await _settle(tester);
  }

  Future<void> setState(WidgetTester tester, UploadState s) async {
    bloc.set(s);
    await tester.pump();
    await tester.pump();
  }

  List<ProcessingStepState> stepStates(WidgetTester tester) =>
      tester.widget<ProcessingStepList>(find.byType(ProcessingStepList)).steps.map((s) => s.state).toList();

  bool canPop(WidgetTester tester) => tester.widget<PopScope>(find.byType(PopScope).last).canPop;

  testWidgets('starts the work once: Mark sends the boxes, a redraw sends the new scale', (tester) async {
    await open(tester);
    expect(bloc.events, [const UploadSaved(_boxes)]);

    bloc.events.clear();
    await tester.pumpWidget(const SizedBox());
    await open(tester, redrawnScale: 39);
    expect(bloc.events, [const UploadScaleRedrawConfirmed(39)]);
  });

  testWidgets('progress: Step 4 of 4, indeterminate steps, wait note, AI caption; no %', (tester) async {
    await open(tester);
    await setState(tester, _saving(UploadPhase.analysing));

    final header = tester.widget<StepProgressHeader>(find.byType(StepProgressHeader));
    expect((header.step, header.totalSteps, header.stepLabel), (4, 4, 'Analyse'));
    expect(find.text(AnalysingScreen.heading), findsOneWidget);
    expect(find.text(AnalysingScreen.outlineStep), findsOneWidget);
    expect(find.text(AnalysingScreen.saveStep), findsOneWidget);
    expect(stepStates(tester), [ProcessingStepState.active, ProcessingStepState.pending]);
    expect(find.text(AnalysingScreen.waitNote), findsOneWidget);
    expect(find.text(kAiMeasuredCaption), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining(RegExp('model|margin|verified', caseSensitive: false)), findsNothing);
    // The only bar is the step header's (4 of 4); the analysis itself has none.
    expect(
      find.descendant(of: find.byType(ProcessingStepList), matching: find.byType(LinearProgressIndicator)),
      findsNothing,
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await setState(tester, _saving(UploadPhase.saving));
    expect(stepStates(tester), [ProcessingStepState.done, ProcessingStepState.active]);
  });

  testWidgets('back is blocked while analysing and saving (system back, swipe); no back arrow or X', (tester) async {
    await open(tester);
    for (final s in [_saving(UploadPhase.analysing), _saving(UploadPhase.saving)]) {
      await setState(tester, s);
      expect(canPop(tester), isFalse);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      // Android back / iOS swipe go through maybePop, which PopScope refuses.
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(find.byType(AnalysingScreen), findsOneWidget);
    }
    // Before the bloc has answered, also blocked.
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(canPop(tester), isFalse);
  });

  testWidgets('success opens the result once', (tester) async {
    await open(tester);
    await setState(tester, _saving(UploadPhase.saving));
    await setState(tester, const UploadState.initial().copyWith(status: UploadStatus.success));
    expect(successCalls, 1);
  });

  group('errors: approved copy and actions, never raw text', () {
    const expected = <UploadFailure, List<String>>{
      UploadFailure.noConnection: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      UploadFailure.timedOut: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      UploadFailure.rejected: [AnalysingScreen.tryAgainLabel, AnalysingScreen.retakeLabel, AnalysingScreen.homeLabel],
      UploadFailure.noWound: [AnalysingScreen.redrawBoxLabel, AnalysingScreen.retakeLabel, AnalysingScreen.homeLabel],
      UploadFailure.savingFailed: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      UploadFailure.boxOutsidePhoto: [
        AnalysingScreen.redrawBoxLabel,
        AnalysingScreen.retakeLabel,
        AnalysingScreen.homeLabel,
      ],
      UploadFailure.unexpected: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      // Unified CV API (P2-B2).
      UploadFailure.signedOut: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      UploadFailure.serviceUnavailable: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
      // T.I.M.E. persistence (P2-C): the check is saved; retry stores only the assessment.
      UploadFailure.assessmentNotSaved: [AnalysingScreen.tryAgainLabel, AnalysingScreen.homeLabel],
    };

    for (final f in UploadFailure.values) {
      testWidgets(f.name, (tester) async {
        await open(tester);
        await setState(
          tester,
          _error(f).copyWith(errorMessage: 'SocketException: Failed host lookup'),
        );
        final (title, message) = AnalysingScreen.failureCopy[f]!;
        expect(find.text(title), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(find.textContaining('SocketException'), findsNothing);
        expect(tester.widgetList<AppButton>(find.byType(AppButton)).map((b) => b.label).toList(), expected[f]);
        expect(canPop(tester), isTrue, reason: 'back works on an error');
        expect(find.byType(ProcessingStepList), findsNothing);
      });
    }

    testWidgets('no wound after a scale redraw: no "Redraw the box" (Mark is not under it)', (tester) async {
      await open(tester, redrawnScale: 39);
      await setState(tester, _error(UploadFailure.noWound));
      expect(find.text(AnalysingScreen.redrawBoxLabel), findsNothing);
      expect(find.text(AnalysingScreen.retakeLabel), findsOneWidget);
    });

    testWidgets('Try again sends one retry; Back to home returns home', (tester) async {
      await open(tester);
      bloc.events.clear();
      await setState(tester, _error(UploadFailure.noConnection));
      await tester.tap(find.text(AnalysingScreen.tryAgainLabel));
      expect(bloc.events, [const UploadRetryRequested()]);

      await tester.tap(find.text(AnalysingScreen.homeLabel));
      await _settle(tester);
      expect(find.byType(AnalysingScreen), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('Retake photo resets and leaves Analyse; Redraw the box goes back one step', (tester) async {
      await open(tester);
      await setState(tester, _error(UploadFailure.noWound));
      await tester.tap(find.text(AnalysingScreen.retakeLabel));
      await _settle(tester);
      expect(bloc.events.last, const UploadRetakeRequested());
      expect(find.byType(AnalysingScreen), findsNothing);

      await tester.tap(find.text('home'));
      await _settle(tester);
      await setState(tester, _error(UploadFailure.noWound));
      await tester.tap(find.text(AnalysingScreen.redrawBoxLabel));
      await _settle(tester);
      expect(find.byType(AnalysingScreen), findsNothing);
    });
  });

  group('scale warning', () {
    final warning = const UploadState.initial().copyWith(status: UploadStatus.scaleWarning);

    testWidgets('dialog copy; back and barrier do not dismiss it; Save anyway sends one event', (tester) async {
      await open(tester);
      bloc.events.clear();
      await setState(tester, warning);
      await _settle(tester);
      expect(find.text(AnalysingScreen.warningMessage), findsOneWidget);
      expect(find.text(AnalysingScreen.redrawLabel), findsOneWidget);
      expect(find.text(AnalysingScreen.saveAnywayLabel), findsOneWidget);
      expect(stepStates(tester), [ProcessingStepState.done, ProcessingStepState.pending], reason: 'result held');

      await tester.binding.handlePopRoute();
      await tester.tapAt(const Offset(5, 5));
      await _settle(tester);
      expect(find.byType(AppDialog), findsOneWidget);

      await tester.tap(find.text(AnalysingScreen.saveAnywayLabel));
      await tester.tap(find.text(AnalysingScreen.saveAnywayLabel), warnIfMissed: false);
      await _settle(tester);
      expect(find.byType(AppDialog), findsNothing);
      expect(bloc.events, [const UploadScaleWarningAccepted()]);
    });

    testWidgets('Redraw reference line sends one redraw request', (tester) async {
      await open(tester);
      bloc.events.clear();
      await setState(tester, warning);
      await _settle(tester);
      await tester.tap(find.text(AnalysingScreen.redrawLabel));
      await _settle(tester);
      expect(bloc.events, [const UploadScaleRedrawRequested()]);
    });
  });

  group('360pt wide at text scale 2.0: no overflow, every action reachable', () {
    const small = Size(360, 640);

    testWidgets('progress', (tester) async {
      await open(tester, size: small, text: 2);
      await setState(tester, _saving(UploadPhase.analysing));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text(kAiMeasuredCaption), 200);
      expect(tester.takeException(), isNull);
    });

    for (final f in [UploadFailure.savingFailed, UploadFailure.rejected, UploadFailure.noWound]) {
      testWidgets('error ${f.name}', (tester) async {
        await open(tester, size: small, text: 2);
        await setState(tester, _error(f));
        expect(tester.takeException(), isNull);
        await tester.scrollUntilVisible(find.text(AnalysingScreen.homeLabel), 200);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('scale warning dialog', (tester) async {
      await open(tester, size: small, text: 2);
      await setState(tester, const UploadState.initial().copyWith(status: UploadStatus.scaleWarning));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text(AnalysingScreen.saveAnywayLabel), findsOneWidget);
    });
  });

  // Real bloc: two quick taps on Try again re-send the photo only once.
  testWidgets('repeat taps on Try again: one retry reaches the Space', (tester) async {
    tester.view.physicalSize = const Size(393, 852) * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
    final repo = _FailingOnceRepo();
    final real = UploadBloc(woundRepository: repo);
    addTearDown(real.close);

    await tester.runAsync(() async {
      real
        ..add(UploadImageCaptured(File('test/fixtures/plain_400x300.jpg')))
        ..add(const UploadUiImageSizeUpdated(400, 300))
        ..add(UploadReferenceScaleSet(40));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: BlocProvider.value(value: real, child: AnalysingScreen(boxes: _boxes, onAnalysisRequested: () {})),
    ));
    for (var i = 0; i < 50 && real.state.status != UploadStatus.error; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    await tester.pump();
    expect(real.state.failure, UploadFailure.noConnection);
    expect(repo.spaceCalls, 1);

    await tester.tap(find.text(AnalysingScreen.tryAgainLabel));
    await tester.tap(find.text(AnalysingScreen.tryAgainLabel));
    await tester.pump();
    for (var i = 0; i < 50 && real.state.status != UploadStatus.success; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    }
    expect(repo.spaceCalls, 2, reason: 'the first attempt plus one retry');
    expect(repo.saves, 1);
  });
}

/// The Space fails once (offline), then succeeds.
class _FailingOnceRepo implements WoundRepository {
  int spaceCalls = 0;
  int saves = 0;

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    spaceCalls++;
    if (spaceCalls == 1) throw const SocketException('offline');
    return InferenceResult(
      overlayBytes: Uint8List(0),
      maskBytes: Uint8List(0),
      tissueBytes: Uint8List(0),
      scores: const [0.9],
      tissueComposition: TissueComposition(
        granulationPercent: 100,
        sloughPercent: 0,
        necroticPercent: 0,
        bestK: 1,
        unclassifiedPixels: 0,
        totalPixels: 1000,
      ),
    );
  }

  @override
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    saves++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The spinners never stop, so pumpAndSettle can't be used: pump through
/// route and dialog transitions instead.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
