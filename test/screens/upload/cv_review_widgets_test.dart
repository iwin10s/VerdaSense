// Widgets of the unified CV flow: the YOLO suggestion on Mark and the
// T.I.M.E. review. States are set directly; no network.
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/bounding_box_screen.dart';
import 'package:verdasense/screens/upload/views/time_review_screen.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

// A 1x1 PNG, so test image decoding is simple.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
final File _photo = File('test/fixtures/exif_orientation_6.jpg'); // 30 × 40

class _Repo implements WoundRepository {
  final saves = <InferenceResult>[];
  @override
  Future<void> saveWoundWithResults({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async =>
      saves.add(inference);

  final assessments = <TimeAssessmentRecord>[];

  @override
  Future<String> saveWoundCheck({
    required File originalImageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
    required InferenceResult inference,
    double? pixelsPerCm,
    String? woundType,
  }) async {
    saves.add(inference);
    return '7';
  }

  @override
  Future<TimeAssessmentRecord> saveTimeAssessment(TimeAssessmentRecord record) async {
    assessments.add(record);
    return record;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CvAnalysisResult _analysis({bool tissue = true, String moistureV6 = 'High'}) => CvAnalysisResult.fromJson({
      'contract_version': 'verdasense.cv.v1',
      'request_id': 'ana-1',
      'status': tissue ? 'complete' : 'partial',
      'image': {'width': 30, 'height': 40},
      'segmentation': {'status': 'ok', 'mask_accepted': true, 'area_px': 300},
      'tissue': tissue
          ? {'status': 'ok', 'necrotic_pct': 0.0, 'slough_pct': 30.0, 'granulation_pct': 70.0}
          : {'status': 'rejected'},
      'ime': {
        'status': 'ok',
        'infection': {'raw_label': 'Non-Infected', 'v6_label': 'Not infected', 'confidence': 0.89},
        'moisture': {'raw_label': 'Wet', 'v6_label': moistureV6, 'confidence': 0.66},
        'edge': {'raw_label': 'Not Advancing', 'v6_label': 'Non-advancing', 'confidence': 0.99},
      },
    });

UploadBloc _bloc(_Repo repo) => UploadBloc(
      woundRepository: repo,
      cvClient: CvAnalysisClient(
        baseUrl: Uri.parse('http://10.0.2.2:8010'),
        accessToken: () async => 't',
        httpClient: MockClient((_) async => http.Response('{}', 500)),
      ),
    );

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 2600) * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
}

void main() {
  group('T.I.M.E. review', () {
    Future<(UploadBloc, _Repo)> pumpReview(WidgetTester tester, CvAnalysisResult r) async {
      await _phone(tester);
      final repo = _Repo();
      final bloc = _bloc(repo);
      addTearDown(bloc.close);
      bloc.emit(bloc.state.copyWith(
        imageFile: _photo,
        status: UploadStatus.reviewing,
        pendingBoxes: () => [BoundingBoxModel(x: 3, y: 4, width: 18, height: 28)],
        pendingImageName: () => 'x.jpg',
        cvResult: () => r,
        pendingInference: () => InferenceResult(
            overlayBytes: _png, maskBytes: _png, tissueBytes: _png, scores: const [0.93], tissueComposition: null),
      ));
      await tester.pumpWidget(BlocProvider.value(
        value: bloc,
        child: MaterialApp(theme: AppTheme.light(), home: const TimeReviewScreen()),
      ));
      await tester.pump();
      return (bloc, repo);
    }

    AppButton save(WidgetTester t) => t.widget<AppButton>(find.byKey(TimeReviewScreen.saveKey));

    testWidgets('AI values start unconfirmed; save needs every confirmation', (tester) async {
      final (bloc, repo) = await pumpReview(tester, _analysis());
      expect(save(tester).onPressed, isNull);
      expect(find.text('Still needed: 6 AI values to confirm.'), findsOneWidget);
      expect(find.text('AI suggestion'), findsNWidgets(6));
      expect(find.text('AI said: Wet'), findsOneWidget);
      expect(find.text(TimeReviewScreen.edgeNote), findsOneWidget);
      for (final f in ['necrotic_pct', 'slough_pct', 'granulation_pct', 'infection', 'moisture', 'edge']) {
        await tester.ensureVisible(find.byKey(TimeReviewScreen.confirmKey(f)));
        await tester.tap(find.byKey(TimeReviewScreen.confirmKey(f)));
        await tester.pump();
      }
      expect(find.text('Confirmed'), findsNWidgets(6));
      expect(save(tester).onPressed, isNotNull, reason: 'empty Notes are allowed');
      await tester.enterText(find.byKey(TimeReviewScreen.notesKey), 'More fluid since Monday');
      await tester.pump();
      await tester.tap(find.byKey(TimeReviewScreen.saveKey));
      await tester.pump();
      await tester.pump();
      expect(repo.saves, hasLength(1));
      expect(repo.assessments.single.notes, 'More fluid since Monday');
      expect(repo.assessments.single.woundId, '7');
      expect(bloc.state.assessment!['notes'].value, 'More fluid since Monday');
      expect(bloc.state.assessment!['notes'].source, FieldSource.manualEntry);
    });

    testWidgets('changing an AI value is a correction; Rolled/undermined can be chosen', (tester) async {
      await pumpReview(tester, _analysis());
      await tester.ensureVisible(find.byKey(TimeReviewScreen.optionKey('edge', 'Rolled/undermined')));
      await tester.tap(find.byKey(TimeReviewScreen.optionKey('edge', 'Rolled/undermined')));
      await tester.pump();
      expect(find.text('Changed by you'), findsOneWidget);
      await tester.ensureVisible(find.byKey(TimeReviewScreen.pctKey('slough_pct')));
      await tester.enterText(find.descendant(of: find.byKey(TimeReviewScreen.pctKey('slough_pct')), matching: find.byType(EditableText)), '20');
      await tester.pump();
      expect(find.textContaining('Total 90%. Adjust'), findsOneWidget, reason: 'totals must reach 100; not auto-fixed');
      expect(save(tester).onPressed, isNull);
    });

    testWidgets('missing tissue stays empty (not 0) and can be entered', (tester) async {
      await pumpReview(tester, _analysis(tissue: false));
      expect(find.text(TimeReviewScreen.partialNote), findsOneWidget);
      expect(find.text('Not available, enter it'), findsNWidgets(3));
      for (final (f, v) in [('necrotic_pct', '0'), ('slough_pct', '40'), ('granulation_pct', '60')]) {
        await tester.ensureVisible(find.byKey(TimeReviewScreen.pctKey(f)));
        await tester.enterText(find.descendant(of: find.byKey(TimeReviewScreen.pctKey(f)), matching: find.byType(EditableText)), v);
        await tester.pump();
      }
      expect(find.text('Entered by you'), findsNWidgets(3));
      expect(find.text('Total 100%'), findsOneWidget);
    });

    testWidgets('an unmapped IME label is not preselected', (tester) async {
      await pumpReview(tester, _analysis(moistureV6: 'Soggy'));
      expect(find.text('AI said: Wet'), findsOneWidget);
      final chips = tester.widgetList<SelectChip>(find.byType(SelectChip)).where((c) => c.selected).map((c) => c.label);
      expect(chips, isNot(contains('Soggy')));
      expect(chips, isNot(contains('High')));
    });
  });

  group('Mark: YOLO suggestion', () {
    Future<UploadBloc> pumpMark(WidgetTester tester, UploadState Function(UploadState) state) async {
      await _phone(tester);
      final bloc = _bloc(_Repo());
      addTearDown(bloc.close);
      bloc.emit(state(bloc.state.copyWith(imageFile: _photo, detectedImagePath: () => _photo.path)));
      await tester.pumpWidget(BlocProvider.value(
        value: bloc,
        child: MaterialApp(theme: AppTheme.light(), home: BoundingBoxScreen(onAnalysisRequested: () {})),
      ));
      await tester.pump();
      await tester.pump();
      return bloc;
    }

    AppButton submit(WidgetTester t) => t.widget<AppButton>(find.byKey(BoundingBoxScreen.submitKey));

    testWidgets('suggested box is shown for review; Redraw clears it', (tester) async {
      await pumpMark(
          tester,
          (s) => s.copyWith(
                detectStatus: CvDetectStatus.suggested,
                suggestedBox: () => const Rect.fromLTRB(3, 4, 21, 32),
                decodedImageSize: () => const Size(30, 40),
              ));
      expect(find.text(BoundingBoxScreen.suggestedMessage), findsOneWidget);
      expect(submit(tester).label, BoundingBoxScreen.useBoxLabel);
      expect(find.text(BoundingBoxScreen.oneWoundNote), findsOneWidget);
      await tester.tap(find.byKey(BoundingBoxScreen.redrawKey));
      await tester.pump();
      expect(submit(tester).label, BoundingBoxScreen.drawPrompt);
      expect(submit(tester).onPressed, isNull);
    });

    testWidgets('no wound found: manual drawing prompt', (tester) async {
      await pumpMark(tester, (s) => s.copyWith(detectStatus: CvDetectStatus.notFound));
      expect(find.text(BoundingBoxScreen.notFoundMessage), findsOneWidget);
      expect(submit(tester).label, BoundingBoxScreen.drawPrompt);
    });

    testWidgets('detection failed: manual drawing still possible, with retry', (tester) async {
      await pumpMark(tester, (s) => s.copyWith(detectStatus: CvDetectStatus.failed));
      expect(find.text(BoundingBoxScreen.detectFailedMessage), findsOneWidget);
      expect(find.byKey(BoundingBoxScreen.retryDetectKey), findsOneWidget);
    });
  });
}
