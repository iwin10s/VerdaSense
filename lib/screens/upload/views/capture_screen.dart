import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/screens/upload/upload_routes.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/views/reference_object.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Capture (upload flow, between Choose and Set scale; not in Stitch, theme
/// only). The photo file is used as captured (decision AU).
class CaptureScreen extends StatefulWidget {
  final VoidCallback onAnalysisRequested;

  const CaptureScreen({super.key, required this.onAnalysisRequested});

  static const String title = 'Take a photo';
  static const String shutterLabel = 'Take photo';
  static const String captureFailed = "Couldn't take the photo. Try again.";
  static const String cameraFailedTitle = "Couldn't open the camera";
  static const String cameraFailedMessage = 'Check camera access in Settings, or go back and choose a photo from your gallery.';
  static const String backLabel = 'Go back';

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> {
  CameraController? _controller;
  Future<void>? _initFuture;

  /// True while a photo is being taken: repeat taps are ignored.
  bool _capturing = false;
  // ReferenceType _referenceType = ReferenceType.coin;

  // Camera initialization
  @override
  void initState() {
    super.initState();
    _initFuture = _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras(); // Fetches available cameras
    final camera = cameras.first; // Select the first one (typically back camera)
    final controller = CameraController(camera, ResolutionPreset.high, enableAudio: false);
    _controller = controller;
    await controller.initialize();
    if (mounted) setState(() {});
  }

  // Always dispose camera resources to prevent memory leaks
  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const MyAppBar(title: CaptureScreen.title, actions: [UploadCloseButton()]),
      body: SafeArea(
        child: Column(
          children: [
            // Camera preview
            Expanded(
              // Waits for camera initialization
              child: FutureBuilder(
                future: _initFuture,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return StateView(
                      kind: StateViewKind.error,
                      layout: StateViewLayout.fullPage,
                      title: CaptureScreen.cameraFailedTitle,
                      message: CaptureScreen.cameraFailedMessage,
                      actionLabel: CaptureScreen.backLabel,
                      onAction: () => Navigator.of(context).maybePop(),
                    );
                  }
                  if (snapshot.connectionState != ConnectionState.done || _controller == null || !_controller!.value.isInitialized) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      CameraPreview(_controller!), // real-time camera view
                    ],
                  );
                },
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ShutterButton(busy: _capturing, onPressed: () async {
                    if (_capturing || _controller == null || !_controller!.value.isInitialized) return;
                    setState(() => _capturing = true);
                    try {
                      final file = await _controller!.takePicture(); // returns an image file
                      final imageFile = File(file.path);
                      if (!context.mounted) return;
                      context.read<UploadBloc>().add(UploadImageCaptured(imageFile));
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          settings: const RouteSettings(name: kSetScaleRoute),
                          builder: (_) => BlocProvider.value(
                            value: context.read<UploadBloc>(),
                            child: ReferenceObjectScreen(
                              onAnalysisRequested: widget.onAnalysisRequested,
                            ),
                          ),
                        ),
                      );
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text(CaptureScreen.captureFailed)),
                      );
                    } finally {
                      if (mounted) setState(() => _capturing = false);
                    }
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  final VoidCallback onPressed;
  final bool busy;
  const _ShutterButton({required this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: !busy,
      label: CaptureScreen.shutterLabel,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: busy ? null : onPressed,
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: busy ? AppColors.textDisabled : AppColors.primary,
            shape: BoxShape.circle,
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onPrimary),
                )
              : const Icon(Icons.camera_alt_outlined, color: AppColors.onPrimary, size: 28),
        ),
      ),
    );
  }
}
