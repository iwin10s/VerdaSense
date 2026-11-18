import 'dart:io';
import 'package:flutter/material.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/components/components.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/measurement/measurement.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/analysing_screen.dart';
import 'package:verdasense/screens/upload/views/bounding_box_screen.dart';
import 'package:verdasense/screens/upload/widgets/length_input_dialog.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';

class ReferenceObjectScreen extends StatefulWidget {
  /// Stable keys for the measurement regression guard
  /// (test/screens/upload/upload_regression_test.dart). Keep them on the same
  /// widgets through any restyle.
  static const Key drawModeKey = ValueKey('reference-draw-mode');
  static const Key canvasKey = ValueKey('reference-canvas');
  static const Key actionKey = ValueKey('reference-action');

  static const String title = 'Set the scale';
  static const String stepSubtitle = 'Step 2 of 4';
  static const String switchToDrawLabel = 'Tap Draw, then mark the ruler';
  static const String redrawLabel = 'Tap Draw, then mark the ruler again';
  static const String drawLineLabel = 'Draw along the ruler or object';
  static const String enterLengthLabel = 'Enter its length (cm)';
  static const String confirmScaleLabel = 'Confirm scale';
  static const String zoomLabel = 'Zoom';
  static const String drawLabel = 'Draw';
  static const String resetLabel = 'Start again';

  final VoidCallback onAnalysisRequested;
  
  const ReferenceObjectScreen({super.key, required this.onAnalysisRequested});

  @override
  State<ReferenceObjectScreen> createState() => _ReferenceObjectScreenState();
}

class _ReferenceObjectScreenState extends State<ReferenceObjectScreen> {
  Offset? _startPoint; 
  Offset? _endPoint; 
  double? _realWorldCm;
  double? _pixelsPerCm;

  int? _originalWidth;
  int? _originalHeight;
  
  bool _isLocked = false;
  final TransformationController _transformController = TransformationController();

  @override
  void initState() {
    super.initState();
    _loadOriginalImageSize();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _loadOriginalImageSize() async {
    final file = context.read<UploadBloc>().state.imageFile;
    if (file == null) return;

    final bytes = await File(file.path).readAsBytes();
    final decoded = await decodeImageFromList(bytes);

    if (mounted) {
      setState(() {
        _originalWidth = decoded.width;
        _originalHeight = decoded.height;
      });
    }
  }

  // --- Button Label Logic ---
  String get _bottomButtonLabel {
    if (_pixelsPerCm != null) return ReferenceObjectScreen.confirmScaleLabel;
    if (_startPoint != null && _endPoint != null) return ReferenceObjectScreen.enterLengthLabel;
    if (_isLocked) return ReferenceObjectScreen.drawLineLabel;
    return context.read<UploadBloc>().state.status == UploadStatus.redrawingScale
        ? ReferenceObjectScreen.redrawLabel
        : ReferenceObjectScreen.switchToDrawLabel;
  }

  // --- Button Action Logic ---
  VoidCallback? _getButtonAction() {
    if (_pixelsPerCm != null) return _navigateToNext;
    if (_startPoint != null && _endPoint != null) return _showWidthDialog;
    return null; 
  }

  // --- Animation to reset zoom ---
  void _resetZoom() {
    // This smoothly returns the image to its original scale and position
    _transformController.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
    final bool isFinalized = _pixelsPerCm != null;

    return Scaffold(
      appBar: const MyAppBar(
        title: ReferenceObjectScreen.title,
        subtitle: ReferenceObjectScreen.stepSubtitle,
        actions: [UploadCloseButton()],
      ),
      body: BlocListener<UploadBloc, UploadState>(
        listenWhen: (prev, curr) =>
            prev.status != curr.status && curr.status == UploadStatus.redrawingScale,
        // "Redraw reference line": start again on this screen.
        listener: (context, state) {
          _resetAll();
          _resetZoom();
        },
        child: Column(
        children: [
          Expanded(
            child: BlocBuilder<UploadBloc, UploadState>(
              builder: (context, state) {
                final file = state.imageFile;
                if (file == null) return const Center(child: Text("No image selected"));
                if (_originalWidth == null) return const Center(child: CircularProgressIndicator());

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final imgW = _originalWidth!.toDouble();
                    final imgH = _originalHeight!.toDouble();
                    final imageSize = Size(imgW, imgH);
                    final fitted = containFit(
                      Size(constraints.maxWidth, constraints.maxHeight),
                      imageSize,
                    );
                    final fittedWidth = fitted.width;
                    final fittedHeight = fitted.height;

                    final baseScale = baseScaleFor(fitted, imageSize);

                    return Container(
                      width: constraints.maxWidth,
                      height: constraints.maxHeight,
                      color: AppColors.surface,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          InteractiveViewer(
                            transformationController: _transformController,
                            minScale: 1.0,
                            maxScale: 5.0,
                            panEnabled: !_isLocked && !isFinalized,
                            scaleEnabled: !_isLocked && !isFinalized,
                            boundaryMargin: EdgeInsets.zero, 
                            clipBehavior: Clip.hardEdge,
                            child: Center( 
                              child: SizedBox(
                                width: fittedWidth,
                                height: fittedHeight,
                                child: Stack(
                                  children: [
                                    Image.file(File(file.path), fit: BoxFit.fill),
                                    IgnorePointer(
                                      ignoring: !_isLocked || isFinalized,
                                      child: GestureDetector(
                                        key: ReferenceObjectScreen.canvasKey,
                                        behavior: HitTestBehavior.opaque,
                                        onPanStart: (details) {
                                          final local = details.localPosition;
                                          final pt = toImagePixels(local, baseScale);
                                          setState(() {
                                            _startPoint = pt;
                                            _endPoint = null;
                                            _pixelsPerCm = null;
                                            _realWorldCm = null;
                                          });
                                        },
                                        onPanUpdate: (details) {
                                          if (_startPoint == null) return;
                                          final local = details.localPosition;
                                          final pt = toImagePixels(local, baseScale);
                                          setState(() => _endPoint = pt);
                                        },
                                        child: CustomPaint(
                                          painter: _ReferencePainter(
                                            startPoint: _startPoint,
                                            endPoint: _endPoint,
                                            scale: baseScale,
                                          ),
                                          size: Size(fittedWidth, fittedHeight),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          if (!isFinalized)
                            Positioned(
                              top: 20,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.scrim,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                padding: const EdgeInsets.all(4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildModeButton(
                                      icon: Icons.zoom_in,
                                      label: ReferenceObjectScreen.zoomLabel,
                                      isActive: !_isLocked,
                                      onTap: () => setState(() => _isLocked = false),
                                    ),
                                    _buildModeButton(
                                      key: ReferenceObjectScreen.drawModeKey,
                                      icon: Icons.edit,
                                      label: ReferenceObjectScreen.drawLabel,
                                      isActive: _isLocked,
                                      onTap: () => setState(() => _isLocked = true),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          if (isFinalized)
                            Positioned(
                              top: 20,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.scrim,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: AppColors.onPrimary.withValues(alpha: 0.24)),
                                ),
                                child: Text(
                                  "Scale: 1px = ${(1 / _pixelsPerCm! * 10).toStringAsFixed(2)} mm",
                                  style: AppTypography.bodyMd.copyWith(color: AppColors.onPrimary, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),

                          if (_startPoint != null)
                            Positioned(
                              top: 16,
                              right: 16,
                              child: Material(
                                color: AppColors.surface,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  icon: const Icon(Icons.refresh),
                                  tooltip: ReferenceObjectScreen.resetLabel,
                                  onPressed: _resetAll,
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.surfaceSubtle,
                                    foregroundColor: AppColors.textBody,
                                    elevation: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // Clears the system navigation bar (Android edge-to-edge, iPhone
          // home indicator); decision AV.
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: AppButton(
                  key: ReferenceObjectScreen.actionKey,
                  label: _bottomButtonLabel,
                  onPressed: _getButtonAction(),
                ),
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildModeButton({Key? key, required IconData icon, required String label, required bool isActive, required VoidCallback onTap}) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? AppColors.primary : AppColors.transparent,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: isActive ? AppColors.onPrimary : AppColors.onPrimary.withValues(alpha: 0.7)),
            const SizedBox(width: 8),
            Text(label, style: AppTypography.bodyMd.copyWith(
              color: isActive ? AppColors.onPrimary : AppColors.onPrimary.withValues(alpha: 0.7),
              fontWeight: FontWeight.w600,
            )),
          ],
        ),
      ),
    );
  }

  // The dialog itself is LengthInputDialog (Batch T-b); applying the value
  // is unchanged.
  Future<void> _showWidthDialog() async {
    final val = await showDialog<double>(
      context: context,
      barrierDismissible: false, // Force the user to interact with the dialog
      builder: (_) => LengthInputDialog(initialCm: _realWorldCm),
    );
    if (val == null || !mounted) return;
    setState(() {
      _realWorldCm = val;
    });
    _calculatePixelsPerCm();
    _resetZoom(); // Reset the image zoom here
  }

  void _resetAll() {
    setState(() {
      _startPoint = null;
      _endPoint = null;
      _realWorldCm = null;
      _pixelsPerCm = null;
    });
  }

  void _calculatePixelsPerCm() {
    if (_startPoint == null || _endPoint == null || _realWorldCm == null) return;
    setState(() => _pixelsPerCm = pixelsPerCm(_startPoint!, _endPoint!, _realWorldCm!));
  }

  void _navigateToNext() {
    final bloc = context.read<UploadBloc>();
    // After "Redraw reference line": the AI result is held, so go straight
    // to Analyse, which checks the new scale and saves (decision AU).
    if (bloc.state.status == UploadStatus.redrawingScale) {
      AnalysingScreen.open(
        context,
        bloc,
        redrawnScale: _pixelsPerCm!,
        onAnalysisRequested: widget.onAnalysisRequested,
      );
      return;
    }
    bloc.add(UploadReferenceScaleSet(_pixelsPerCm!));
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<UploadBloc>(),
          child: BoundingBoxScreen(onAnalysisRequested: widget.onAnalysisRequested),
        ),
      ),
    );
  }
}

class _ReferencePainter extends CustomPainter {
  final Offset? startPoint;
  final Offset? endPoint;
  final double scale;

  _ReferencePainter({required this.startPoint, required this.endPoint, required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    if (startPoint == null || endPoint == null) return;
    final start = Offset(startPoint!.dx * scale, startPoint!.dy * scale);
    final end = Offset(endPoint!.dx * scale, endPoint!.dy * scale);
    // Deliberately high-contrast, not brand colours (§7, decided).
    final dot = Paint()..color = AppColors.measurePoint..style = PaintingStyle.fill;
    final line = Paint()..color = AppColors.measureLine..strokeWidth = 3..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    canvas.drawCircle(start, 5, dot);
    canvas.drawCircle(end, 5, dot);
    canvas.drawLine(start, end, line);
  }

  @override
  bool shouldRepaint(covariant _ReferencePainter oldDelegate) => true;
}