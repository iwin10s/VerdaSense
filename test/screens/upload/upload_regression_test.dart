import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/bounding_box_screen.dart';
import 'package:verdasense/screens/upload/views/reference_object.dart';
import 'package:verdasense/screens/upload/widgets/length_input_dialog.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';
// InferenceResult isn't exported by the package barrel; the repository
// interface isn't changed for a test.
// ignore: implementation_imports
import 'package:wound_repository/src/models/inference_results.dart';

/// REGRESSION GUARD for stored measurement values (release checklist; the
/// upload restyle must keep this file green **unchanged**).
///
/// Drives the real Set scale and Mark screens with the same gestures on the
/// same phone-sized surface, then the real UploadBloc save, and checks the
/// values that get stored: pixels per cm, the Mark screen's measured body
/// size (sent as the UI image size), the boxes in image pixels, the box
/// area and the mask area. Expected values are literals pinned from the
/// code as it was before the restyle (18 Nov 2026).
class _Recording implements WoundRepository {
  _Recording(this.totalPixels);

  final int totalPixels;
  List<BoundingBoxModel>? segmentedBoxes;
  List<BoundingBoxModel>? savedBoxes;
  double? savedPixelsPerCm;
  String? savedWoundType;
  TissueComposition? savedComposition;

  @override
  Future<InferenceResult> getSegmentationMask({
    required File imageFile,
    required String imageName,
    required List<BoundingBoxModel> boxes,
  }) async {
    segmentedBoxes = boxes;
    return InferenceResult(
      overlayBytes: Uint8List(0),
      maskBytes: Uint8List(0),
      tissueBytes: Uint8List(0),
      scores: const [0.95],
      tissueComposition: TissueComposition(
        granulationPercent: 60,
        sloughPercent: 30,
        necroticPercent: 10,
        bestK: 3,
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
    savedBoxes = boxes;
    savedPixelsPerCm = pixelsPerCm;
    savedWoundType = woundType;
    savedComposition = inference.tissueComposition;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// What one run stores.
class _Run {
  _Run({
    required this.pixelsPerCm,
    required this.uiSize,
    required this.box,
    required this.boxAreaCm2,
    required this.maskAreaCm2,
    required this.woundType,
  });

  final double pixelsPerCm;
  final Size uiSize;
  final BoundingBoxModel box;
  final double boxAreaCm2;
  final double maskAreaCm2;
  final String? woundType;

  @override
  String toString() => 'ppc=$pixelsPerCm ui=${uiSize.width}x${uiSize.height} '
      'box=(${box.x}, ${box.y}, ${box.width}, ${box.height}) '
      'boxArea=$boxAreaCm2 maskArea=$maskAreaCm2 type=$woundType';
}

/// iPhone-sized surface (logical points).
const Size _screen = Size(393, 852);

Future<void> _realAsync(WidgetTester tester, [int ms = 100]) =>
    tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await _realAsync(tester, 30);
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A finger-like drag: many small moves, as on a device.
Future<void> _drag(WidgetTester tester, Offset from, Offset to) async {
  final g = await tester.startGesture(from);
  await tester.pump(const Duration(milliseconds: 16));
  const steps = 40;
  for (var i = 1; i <= steps; i++) {
    await g.moveTo(Offset.lerp(from, to, i / steps)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await g.up();
  await tester.pump();
}

Future<_Run> _measure(WidgetTester tester, String fixture) async {
  tester.view.physicalSize = _screen * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);

  final repo = _Recording(5000);
  final bloc = UploadBloc(woundRepository: repo)
    ..add(UploadImageCaptured(File(fixture)))
    ..add(const UploadWoundTypeSet('Leg'));
  addTearDown(bloc.close);
  // As in the app, the photo is in the bloc before Set scale opens.
  await tester.pump();
  expect(bloc.state.imageFile, isNotNull);

  // Built in real time: the screen decodes the photo in initState, and an
  // engine decode started under the test's fake clock never completes.
  await tester.runAsync(() => tester.pumpWidget(
        BlocProvider.value(
          value: bloc,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: ReferenceObjectScreen(onAnalysisRequested: () {}),
          ),
        ),
      ));
  // The screen decodes the photo for its size before showing it.
  for (var i = 0; i < 50 && find.byKey(ReferenceObjectScreen.drawModeKey).evaluate().isEmpty; i++) {
    await _realAsync(tester, 50);
    await tester.pump(const Duration(milliseconds: 50));
  }

  // Set scale: Draw mode, a line across the middle of the photo, 2 cm.
  await tester.tap(find.byKey(ReferenceObjectScreen.drawModeKey));
  await tester.pump();
  final canvas = tester.getRect(find.byKey(ReferenceObjectScreen.canvasKey));
  final lineStart = canvas.topLeft + Offset(canvas.width * 0.2, canvas.height * 0.5);
  final lineEnd = canvas.topLeft + Offset(canvas.width * 0.8, canvas.height * 0.5);
  await _drag(tester, lineStart, lineEnd);
  await tester.tap(find.byKey(ReferenceObjectScreen.actionKey)); // enter the length
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.enterText(find.byKey(LengthInputDialog.fieldKey), '2');
  await tester.tap(find.byKey(LengthInputDialog.confirmKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(ReferenceObjectScreen.actionKey)); // confirm the scale → Mark
  await _settle(tester);
  expect(find.byType(BoundingBoxScreen), findsOneWidget);

  // Mark: one box around the middle of the screen's image area.
  final area = tester.getRect(find.byKey(BoundingBoxScreen.canvasKey));
  await _drag(tester, area.center - const Offset(60, 50), area.center + const Offset(70, 40));
  await _settle(tester);
  await tester.tap(find.byKey(BoundingBoxScreen.submitKey));
  for (var i = 0; i < 10 && repo.savedBoxes == null; i++) {
    await _settle(tester); // decodes the photo again, then "saves"
  }

  final box = repo.savedBoxes!.single;
  final ppc = repo.savedPixelsPerCm!;
  expect(repo.segmentedBoxes, repo.savedBoxes, reason: 'the Space gets the stored boxes');
  return _Run(
    pixelsPerCm: ppc,
    uiSize: Size(bloc.state.uiImageWidth!, bloc.state.uiImageHeight!),
    box: box,
    boxAreaCm2: boxArea([Size(box.width, box.height)], ppc).value,
    maskAreaCm2: maskArea(repo.savedComposition!.totalPixels, ppc)!.value,
    woundType: repo.savedWoundType,
  );
}

/// Exact equality on purpose: the same inputs through the same maths give
/// the same doubles. Any difference means geometry changed.
void _expectRun(_Run run, {
  required double ppc,
  required Size ui,
  required List<double> box,
  required double boxArea,
  required double maskArea,
}) {
  expect(run.pixelsPerCm, ppc, reason: 'pixels per cm');
  expect(run.uiSize, ui, reason: "Mark screen's body size (sent as the UI image size)");
  expect([run.box.x, run.box.y, run.box.width, run.box.height], box, reason: 'box in image pixels');
  expect(run.boxAreaCm2, boxArea, reason: 'box area cm²');
  expect(run.maskAreaCm2, maskArea, reason: 'mask area cm² (5000 px)');
  expect(run.woundType, 'Leg');
}

void main() {
  testWidgets('landscape photo (400 × 300): stored values unchanged', (tester) async {
    final run = await _measure(tester, 'test/fixtures/plain_400x300.jpg');
    _expectRun(
      run,
      ppc: 99.0,
      ui: const Size(393.0, 727.0),
      box: const [138.93129770992365, 99.10941475826972, 132.31552162849871, 91.60305343511449],
      boxArea: 1.2366601161137043,
      maskArea: 0.5101520253035404,
    );
  });

  testWidgets('portrait photo (EXIF orientation 6, upright 30 × 40): stored values unchanged', (tester) async {
    final run = await _measure(tester, 'test/fixtures/exif_orientation_6.jpg');
    _expectRun(
      run,
      ppc: 7.425000000000002,
      ui: const Size(393.0, 727.0),
      box: const [10.419847328244275, 16.18320610687023, 9.923664122137405, 6.870229007633586],
      boxArea: 1.2366601161137036,
      maskArea: 90.69369338729604,
    );
  });
}
