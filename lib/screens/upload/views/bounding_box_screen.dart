import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/components/components.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/screens/upload/views/analysing_screen.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';

/// Screen allowing user to draw/adjust a bounding box on the selected image.
class BoundingBoxScreen extends StatefulWidget {
  final VoidCallback onAnalysisRequested;
  
  const BoundingBoxScreen({super.key, required this.onAnalysisRequested});

  /// Stable keys for the measurement regression guard
  /// (test/screens/upload/upload_regression_test.dart). Keep them on the same
  /// widgets through any restyle.
  static const Key canvasKey = ValueKey('mark-canvas');
  static const Key submitKey = ValueKey('mark-submit');

  static const String title = 'Mark the wound';
  static const String stepSubtitle = 'Step 3 of 4';
  static const String drawPrompt = 'Draw a box slightly larger than the wound';
  static String analyseLabel(int boxes) => 'Analyse $boxes wound region${boxes == 1 ? '' : 's'}';
  static String regionsLabel(int boxes) => '$boxes wound region${boxes == 1 ? '' : 's'}';
  static const Key sizeChangedKey = ValueKey('mark-size-changed');
  static const String sizeChangedNote = 'The screen changed size; draw the box again.';


  @override
  State<BoundingBoxScreen> createState() => _BoundingBoxScreenState();
}

// lets the user draw multiple bounding boxes
class _BoundingBoxScreenState extends State<BoundingBoxScreen> {
  List<Rect> _boxes = [];
  Offset? _dragStart;
  Rect? _startBox;
  int? _draggedBoxIndex;

  /// Boxes are in screen coordinates for this body size. If it changes
  /// (rotation, split-screen, foldables), they'd be converted against the
  /// wrong size, so they're cleared and the user draws again (decision AV).
  Size? _bodySize;
  bool _sizeChanged = false;

  void _checkBodySize(Size size) {
    final previous = _bodySize;
    _bodySize = size;
    if (previous == null || previous == size || (_boxes.isEmpty && _dragStart == null)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _boxes = [];
        _dragStart = null;
        _startBox = null;
        _draggedBoxIndex = null;
        _sizeChanged = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(
        title: BoundingBoxScreen.title,
        subtitle: BoundingBoxScreen.stepSubtitle,
        actions: [UploadCloseButton()],
      ),
      // FIX: Move button to bottomNavigationBar to prevent overlap
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: BlocBuilder<UploadBloc, UploadState>(
            builder: (context, state) {
              final saving = state.status == UploadStatus.saving;
              // Held at 48 (§7): the button's height sets the body size
              // that is sent as the UI image size.
              return SizedBox(
                height: 48,
                child: AppButton(
                  key: BoundingBoxScreen.submitKey,
                  label: _boxes.isEmpty ? BoundingBoxScreen.drawPrompt : BoundingBoxScreen.analyseLabel(_boxes.length),
                  isLoading: saving,
                  // Repeat taps while saving do nothing (UploadBloc ignores
                  // a second save too).
                  onPressed: _boxes.isEmpty || saving ? null : () => _analyse(context),
                ),
              );
            },
          ),
        ),
      ),
      body: BlocBuilder<UploadBloc, UploadState>(
        builder: (context, state) {
          final file = state.imageFile;
          if (file == null) return const Center(child: Text('No image selected'));

          return LayoutBuilder(
            builder: (context, constraints) {
              final uiWidth = constraints.maxWidth;
              final uiHeight = constraints.maxHeight;
              _checkBodySize(Size(uiWidth, uiHeight));

              WidgetsBinding.instance.addPostFrameCallback((_) {
                context.read<UploadBloc>().add(UploadUiImageSizeUpdated(uiWidth, uiHeight));
              });
              
              return Stack(
                children: [
                  Positioned.fill(
                    child: Image.file(File(file.path), fit: BoxFit.contain),
                  ),
                  Positioned.fill(
                    child: GestureDetector(
                      key: BoundingBoxScreen.canvasKey,
                      onPanStart: (details) {
                        final start = details.localPosition;
                        if (_sizeChanged) setState(() => _sizeChanged = false);
                        final deleteIndex = _getDeleteButtonAtPosition(start);
                        if (deleteIndex != null) {
                          setState(() => _boxes.removeAt(deleteIndex));
                          return;
                        }
                        _draggedBoxIndex = _getBoxAtPosition(start);
                        if (_draggedBoxIndex != null) {
                          _dragStart = start;
                          _startBox = _boxes[_draggedBoxIndex!];
                        } else {
                          _dragStart = start;
                          _startBox = Rect.fromLTWH(start.dx, start.dy, 0, 0);
                          _boxes.add(_startBox!);
                        }
                        setState(() {});
                      },
                      onPanUpdate: (details) {
                        if (_dragStart == null || _startBox == null) return;
                        final current = details.localPosition;
                        if (_draggedBoxIndex != null) {
                          final dx = current.dx - _dragStart!.dx;
                          final dy = current.dy - _dragStart!.dy;
                          var newBox = _startBox!.translate(dx, dy);
                          newBox = Rect.fromLTWH(
                            newBox.left.clamp(0.0, constraints.maxWidth - newBox.width),
                            newBox.top.clamp(0.0, constraints.maxHeight - newBox.height),
                            newBox.width,
                            newBox.height,
                          );
                          _boxes[_draggedBoxIndex!] = newBox;
                        } else {
                          final left = math.min(_dragStart!.dx, current.dx);
                          final top = math.min(_dragStart!.dy, current.dy);
                          final right = math.max(_dragStart!.dx, current.dx);
                          final bottom = math.max(_dragStart!.dy, current.dy);
                          _boxes[_boxes.length - 1] = Rect.fromLTRB(left, top, right, bottom);
                        }
                        setState(() {});
                      },
                      onPanEnd: (_) {
                        if (_draggedBoxIndex == null && _boxes.isNotEmpty) {
                          if (_boxes.last.width < 15 || _boxes.last.height < 15) _boxes.removeLast();
                        }
                        _dragStart = null;
                        _startBox = null;
                        _draggedBoxIndex = null;
                        setState(() {});
                      },
                      child: CustomPaint(painter: _BoxPainter(_boxes)),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(16)),
                      child: Text(BoundingBoxScreen.regionsLabel(_boxes.length),
                        style: AppTypography.labelMd.copyWith(color: AppColors.onPrimary, fontSize: 14)),
                    ),
                  ),
                  // An overlay, so the body size (§7) doesn't change.
                  if (_sizeChanged)
                    const Positioned(
                      left: AppSpacing.md,
                      right: AppSpacing.md,
                      bottom: AppSpacing.md,
                      child: IgnorePointer(
                        child: InfoBanner(
                          key: BoundingBoxScreen.sizeChangedKey,
                          tone: InfoBannerTone.warning,
                          message: BoundingBoxScreen.sizeChangedNote,
                        ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// Opens Analyse, which sends these boxes (decision AU). Once it's open
  /// this screen isn't the current route, so a repeat tap does nothing.
  void _analyse(BuildContext context) {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    AnalysingScreen.open(
      context,
      context.read<UploadBloc>(),
      boxes: List.of(_boxes),
      onAnalysisRequested: widget.onAnalysisRequested,
    );
  }

  int? _getBoxAtPosition(Offset position) {
    for (int i = _boxes.length - 1; i >= 0; i--) {
      if (_boxes[i].contains(position)) return i;
    }
    return null;
  }

  int? _getDeleteButtonAtPosition(Offset position) {
    const btnSize = 28.0;
    for (int i = 0; i < _boxes.length; i++) {
      final box = _boxes[i];
      final deleteRect = Rect.fromLTWH(box.right - btnSize/2, box.top - btnSize/2, btnSize, btnSize);
      if (deleteRect.contains(position)) return i;
    }
    return null;
  }
}

class _BoxPainter extends CustomPainter {
  final List<Rect> boxes;
  _BoxPainter(this.boxes);

  @override
  void paint(Canvas canvas, Size size) {
    if (boxes.isEmpty) return;
    // Colours only (§7): geometry below is unchanged.
    final fillPaint = Paint()..color = AppColors.primary.withValues(alpha: 0.2)..style = PaintingStyle.fill;
    final strokePaint = Paint()..color = AppColors.primary..style = PaintingStyle.stroke..strokeWidth = 2;
    final delBg = Paint()..color = AppColors.danger..style = PaintingStyle.fill;
    final xStroke = Paint()..color = AppColors.onPrimary..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round;

    for (final box in boxes) {
      canvas.drawRect(box, fillPaint);
      canvas.drawRect(box, strokePaint);
      final center = Offset(box.right, box.top);
      canvas.drawCircle(center, 12, delBg);
      const p = 5.0;
      canvas.drawLine(center + const Offset(-p, -p), center + const Offset(p, p), xStroke);
      canvas.drawLine(center + const Offset(p, -p), center + const Offset(-p, p), xStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _BoxPainter oldDelegate) => true;
}


