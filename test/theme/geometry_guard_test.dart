// Geometry guard (component_inventory.md §7).
//
// Wound measurements depend on the layout of ReferenceObjectScreen and
// BoundingBoxScreen: the app bar height, the bottom button area and therefore
// the size of the image area. The theme must not change any of them.
//
// Each screen is pumped twice: under the pre-redesign ThemeData (copied
// verbatim from app_view.dart before Batch 0) and under AppTheme.light().
// App bar, bottom button and image-area rects must be identical, and must
// match the known pre-redesign values.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/bounding_box_screen.dart';
import 'package:verdasense/screens/upload/views/reference_object.dart';
import 'package:verdasense/theme/app_theme.dart';
import 'package:wound_repository/wound_repository.dart';

/// Repository stub: these tests never reach the repository.
class _UnusedWoundRepository implements WoundRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Not used by the geometry guard');
}

/// The light ThemeData used before Batch 0 (app_view.dart, commit 3f25f4c).
ThemeData _legacyTheme() => ThemeData(
      fontFamily: 'Poppins',
      colorScheme: const ColorScheme.light(
        surface: Color.fromARGB(255, 255, 255, 255),
        onSurface: Colors.black,
        primary: Color.fromARGB(255, 47, 124, 165),
        onPrimary: Colors.white,
      ),
    );

/// Phone-sized surface (iPhone 15: 393 × 852 logical px).
const Size _surface = Size(393, 852);

/// Pre-redesign values that must never change.
const double _appBarHeight = kToolbarHeight + 1; // MyAppBar.preferredSize
const double _boundingBoxButtonHeight = 48; // bottom AppButton, held at 48
const double _referenceButtonHeight = 54; // reference_object.dart bottom button

class _Layout {
  _Layout(this.appBar, this.buttons, this.imageAreas);
  final Rect appBar;
  final List<Rect> buttons;
  final List<Rect> imageAreas;

  @override
  String toString() => 'appBar: $appBar\nbuttons: $buttons\nimageAreas: $imageAreas';
}

Future<File> _writeTestImage() async {
  // 300 × 400 portrait: letterboxed on a phone body, like a real photo.
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(const Rect.fromLTWH(0, 0, 300, 400), Paint()..color = const Color(0xFF808080));
  final image = await recorder.endRecording().toImage(300, 400);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = await Directory.systemTemp.createTemp('geometry_guard');
  final file = File('${dir.path}/wound.png');
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  return file;
}

Future<_Layout> _pump(
  WidgetTester tester, {
  required ThemeData theme,
  required File image,
  required Widget screen,
  required Type screenType,
}) async {
  tester.view.physicalSize = _surface * tester.view.devicePixelRatio;
  addTearDown(tester.view.resetPhysicalSize);

  final bloc = UploadBloc(woundRepository: _UnusedWoundRepository())
    ..add(UploadImageCaptured(image));
  addTearDown(bloc.close);

  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: BlocProvider<UploadBloc>.value(value: bloc, child: screen),
      ),
    );
    // Let the image file be read and decoded (real I/O).
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump();
  await tester.pump();

  Finder inScreen(Finder f) => find.descendant(of: find.byType(screenType), matching: f);

  return _Layout(
    tester.getRect(inScreen(find.byType(AppBar))),
    // The bottom action button, by its stable key (it was an ElevatedButton
    // before the upload restyle, decision AU; the rect checks are unchanged).
    [BoundingBoxScreen.submitKey, ReferenceObjectScreen.actionKey]
        .map(find.byKey)
        .where((f) => inScreen(f).evaluate().isNotEmpty)
        .map((f) => tester.getRect(inScreen(f)))
        .toList(),
    inScreen(find.byType(LayoutBuilder)).evaluate().map((e) => tester.getRect(find.byWidget(e.widget))).toList(),
  );
}

void main() {
  late File image;

  setUpAll(() async {
    image = await _writeTestImage();
  });

  testWidgets('BoundingBoxScreen layout is identical under the new theme', (tester) async {
    Widget screen() => BoundingBoxScreen(onAnalysisRequested: () {});

    final legacy = await _pump(tester,
        theme: _legacyTheme(), image: image, screen: screen(), screenType: BoundingBoxScreen);
    final current = await _pump(tester,
        theme: AppTheme.light(), image: image, screen: screen(), screenType: BoundingBoxScreen);

    expect(legacy.appBar.height, _appBarHeight);
    expect(legacy.buttons, hasLength(1));
    expect(legacy.buttons.single.height, _boundingBoxButtonHeight);
    // Body = surface − app bar − bottom bar (button 48 + bottom padding 20).
    expect(legacy.imageAreas, contains(Rect.fromLTWH(0, _appBarHeight, _surface.width,
        _surface.height - _appBarHeight - _boundingBoxButtonHeight - 20)));

    expect(current.appBar, legacy.appBar, reason: '$current\nvs legacy\n$legacy');
    expect(current.buttons, legacy.buttons, reason: '$current\nvs legacy\n$legacy');
    expect(current.imageAreas, legacy.imageAreas, reason: '$current\nvs legacy\n$legacy');
  });

  testWidgets('ReferenceObjectScreen layout is identical under the new theme', (tester) async {
    Widget screen() => ReferenceObjectScreen(onAnalysisRequested: () {});

    final legacy = await _pump(tester,
        theme: _legacyTheme(), image: image, screen: screen(), screenType: ReferenceObjectScreen);
    final current = await _pump(tester,
        theme: AppTheme.light(), image: image, screen: screen(), screenType: ReferenceObjectScreen);

    expect(legacy.appBar.height, _appBarHeight);
    expect(legacy.buttons.map((r) => r.height), contains(_referenceButtonHeight));
    // Image area = surface − app bar − button container (16 + 54 + 32).
    // Present only once the image has been decoded, so this also proves the
    // real image layout was measured.
    expect(legacy.imageAreas, contains(Rect.fromLTWH(0, _appBarHeight, _surface.width,
        _surface.height - _appBarHeight - (16 + _referenceButtonHeight + 32))));

    expect(current.appBar, legacy.appBar, reason: '$current\nvs legacy\n$legacy');
    expect(current.buttons, legacy.buttons, reason: '$current\nvs legacy\n$legacy');
    expect(current.imageAreas, legacy.imageAreas, reason: '$current\nvs legacy\n$legacy');
  });
}
