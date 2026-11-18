import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/scale_check.dart';
import 'package:wound_repository/wound_repository.dart';
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

/// Configurable Space + save; records every call.
class _Repo implements WoundRepository {
  int totalPixels = 20000;
  final List<Object> spaceErrors = [];
  final List<Object> saveErrors = [];
  final spaceCalls = <List<BoundingBoxModel>>[];
  final saves = <({List<BoundingBoxModel> boxes, double? ppc, String imageName})>[];

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    spaceCalls.add(boxes);
    if (spaceErrors.isNotEmpty) throw spaceErrors.removeAt(0);
    return InferenceResult(
      overlayBytes: Uint8List(0),
      maskBytes: Uint8List(0),
      tissueBytes: Uint8List(0),
      scores: const [0.95],
      tissueComposition: TissueComposition(
        granulationPercent: 100,
        sloughPercent: 0,
        necroticPercent: 0,
        bestK: 1,
        unclassifiedPixels: 0,
        totalPixels: totalPixels,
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
    if (saveErrors.isNotEmpty) throw saveErrors.removeAt(0);
    saves.add((boxes: boxes, ppc: pixelsPerCm, imageName: imageName));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final File _photo = File('test/fixtures/exif_orientation_6.jpg'); // displays 30 × 40
const _box = [Rect.fromLTRB(100, 100, 200, 300)]; // UI area 300 × 400 → (10, 10, 10, 20) px

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Repo repo;
  late UploadBloc bloc;
  late List<UploadState> states;
  late StreamSubscription<UploadState> sub;
  ScaleSample? previous;

  Future<void> settle([bool Function()? until]) async {
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (until != null && until()) break;
    }
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }

  bool settled() => const {
        UploadStatus.success,
        UploadStatus.error,
        UploadStatus.scaleWarning,
      }.contains(bloc.state.status);

  setUp(() async {
    repo = _Repo();
    previous = null;
    bloc = UploadBloc(woundRepository: repo, previousCheckOf: (_) => previous);
    states = [];
    sub = bloc.stream.listen(states.add);
    bloc
      ..add(UploadImageCaptured(_photo))
      ..add(const UploadWoundTypeSet('Leg'))
      ..add(const UploadUiImageSizeUpdated(300, 400))
      ..add(UploadReferenceScaleSet(40));
    await settle();
    states.clear();
  });

  tearDown(() async {
    await sub.cancel();
    await bloc.close();
  });

  Future<void> analyse() async {
    bloc.add(const UploadSaved(_box));
    await settle(settled);
  }

  test('phases: analysing → saving → success; boxes held then cleared result', () async {
    await analyse();
    final phases = states.where((s) => s.status == UploadStatus.saving).map((s) => s.phase).toSet();
    expect(phases, {UploadPhase.analysing, UploadPhase.saving});
    expect(bloc.state.status, UploadStatus.success);
    expect(repo.spaceCalls, hasLength(1));
    expect(repo.saves.single.ppc, 40);
    final b = repo.saves.single.boxes.single;
    expect((b.x, b.y, b.width, b.height), (10.0, 10.0, 10.0, 20.0), reason: 'same conversion as before');
  });

  group('failure kinds (never raw text on screen)', () {
    final cases = <String, (Object, UploadFailure)>{
      'no connection': (const SocketException('Failed host lookup'), UploadFailure.noConnection),
      'timed out': (TimeoutException('The analysis server did not respond.'), UploadFailure.timedOut),
      'sleeping Space (503)': (Exception('Gradio upload failed: 503 Service Unavailable'), UploadFailure.timedOut),
      'rejected': (Exception('Segmentation API rejected request (Status 422)'), UploadFailure.rejected),
      'no result': (Exception('No complete result found in Gradio SSE response.'), UploadFailure.rejected),
      'no wound': (Exception('No wound detected (Confidence too low). Try adjusting the box.'), UploadFailure.noWound),
      'anything else': (StateError('boom'), UploadFailure.unexpected),
    };
    for (final entry in cases.entries) {
      test(entry.key, () async {
        repo.spaceErrors.add(entry.value.$1);
        await analyse();
        expect(bloc.state.status, UploadStatus.error);
        expect(bloc.state.failure, entry.value.$2);
        expect(repo.saves, isEmpty);
      });
    }

    test('saving failed: kind savingFailed, AI result held', () async {
      repo.saveErrors.add(Exception('StorageException: 500'));
      await analyse();
      expect(bloc.state.failure, UploadFailure.savingFailed);
      expect(bloc.state.pendingInference, isNotNull);
    });

    test('box outside the photo: kind boxOutsidePhoto, no Space call', () async {
      bloc.add(const UploadSaved([Rect.fromLTRB(-90, -90, -10, -10)]));
      await settle(settled);
      expect(bloc.state.failure, UploadFailure.boxOutsidePhoto);
      expect(repo.spaceCalls, isEmpty);
    });
  });

  group('Try again', () {
    test('after a Space error: re-sends the same photo and boxes', () async {
      repo.spaceErrors.add(const SocketException('offline'));
      await analyse();
      final firstBoxes = repo.spaceCalls.single;
      final name = bloc.state.pendingImageName;
      bloc.add(const UploadRetryRequested());
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(repo.spaceCalls, hasLength(2));
      expect(repo.spaceCalls.last, firstBoxes);
      expect(repo.saves.single.imageName, name, reason: 'same file name');
    });

    test('after a save error: re-saves with no second Space call', () async {
      repo.saveErrors.add(Exception('StorageException'));
      await analyse();
      bloc.add(const UploadRetryRequested());
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(repo.spaceCalls, hasLength(1));
      expect(repo.saves, hasLength(1));
    });

    test('ignored unless there is an error', () async {
      await analyse();
      bloc.add(const UploadRetryRequested());
      await settle();
      expect(repo.spaceCalls, hasLength(1));
      expect(repo.saves, hasLength(1));
    });
  });

  group('scale check', () {
    // Previous: 40 px/cm, 20,000 px. This check: 20 px/cm (−50%), 20,000 px.
    setUp(() {
      previous = const ScaleSample(pixelsPerCm: 40, maskPixels: 20000);
    });

    Future<void> analyseAt20() async {
      bloc.add(UploadReferenceScaleSet(20));
      await settle();
      await analyse();
    }

    test('warning holds the result: nothing saved yet', () async {
      await analyseAt20();
      expect(bloc.state.status, UploadStatus.scaleWarning);
      expect(bloc.state.pendingInference, isNotNull);
      expect(repo.saves, isEmpty);
    });

    test('no warning for a consistent scale', () async {
      await analyse(); // 40 px/cm, same as before
      expect(bloc.state.status, UploadStatus.success);
    });

    test('"Save anyway" saves with the scale as drawn, no second Space call', () async {
      await analyseAt20();
      bloc.add(const UploadScaleWarningAccepted());
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(repo.saves.single.ppc, 20);
      expect(repo.spaceCalls, hasLength(1));
    });

    test('redraw → still off → warns again → redraw → fine → saves with the new scale; one Space call', () async {
      await analyseAt20();
      bloc.add(const UploadScaleRedrawRequested());
      await settle();
      expect(bloc.state.status, UploadStatus.redrawingScale);

      bloc.add(const UploadScaleRedrawConfirmed(21)); // still −47.5%
      await settle(settled);
      expect(bloc.state.status, UploadStatus.scaleWarning, reason: 'the check runs again');
      expect(repo.saves, isEmpty);

      bloc.add(const UploadScaleRedrawRequested());
      await settle();
      bloc.add(const UploadScaleRedrawConfirmed(39));
      await settle(() => bloc.state.status == UploadStatus.success);
      expect(repo.saves.single.ppc, 39);
      expect(repo.spaceCalls, hasLength(1), reason: 'one Space call total');
    });

    test('different site: no previous check, no warning', () async {
      previous = null;
      await analyseAt20();
      expect(bloc.state.status, UploadStatus.success);
    });
  });

  test('Retake keeps the site and the list, clears the photo and everything held', () async {
    repo.spaceErrors.add(const SocketException('offline'));
    await analyse();
    bloc.add(const UploadRetakeRequested());
    await settle();
    expect(bloc.state.woundType, 'Leg');
    expect(bloc.state.imageFile, isNull);
    expect(bloc.state.pendingBoxes, isNull);
    expect(bloc.state.pixelsPerCm, isNull);
    expect(bloc.state.status, UploadStatus.initial);
  });
}
