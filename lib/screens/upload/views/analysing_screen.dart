import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/shared/area_mapping.dart' show kAiMeasuredCaption;
import 'package:verdasense/screens/upload/blocs/upload_bloc.dart';
import 'package:verdasense/screens/upload/upload_flow.dart' show kUploadFlowRoute;
import 'package:verdasense/screens/upload/upload_routes.dart';
import 'package:verdasense/screens/upload/views/time_review_screen.dart';
import 'package:wound_repository/wound_repository.dart' show CvBoxOrigin;
import 'package:verdasense/screens/upload/widgets/processing_step_list.dart';
import 'package:verdasense/screens/upload/widgets/upload_close_button.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Step 4 of 4: Analyse (Stitch "Step 3 of 3: Analysing" and "Analysis
/// Incomplete", decision AU). Starts the work itself — a new analysis of
/// [boxes] from Mark, or the held result with a [redrawnScale] from Set
/// scale — so no result can arrive before it listens.
///
/// While analysing or saving, back is **blocked** (system back, iOS swipe,
/// Android back; no back arrow or X): a request already sent to the Space
/// can't be withdrawn, so leaving couldn't promise "no save". Errors are
/// full-page with readable copy and their actions; success opens the
/// wound's Latest tab via [onAnalysisRequested].
class AnalysingScreen extends StatefulWidget {
  const AnalysingScreen(
      {super.key, this.boxes, this.boxOrigin, this.redrawnScale, required this.onAnalysisRequested})
      : assert((boxes == null) != (redrawnScale == null));

  /// From Mark: the boxes in UI coordinates (as before).
  final List<Rect>? boxes;

  /// Unified CV: whether [boxes] is the YOLO suggestion accepted unchanged.
  final CvBoxOrigin? boxOrigin;

  /// From Set scale after "Redraw reference line".
  final double? redrawnScale;

  final VoidCallback onAnalysisRequested;

  /// Pushes the screen on [bloc] (named, so other steps can find it).
  static Future<void> open(
    BuildContext context,
    UploadBloc bloc, {
    List<Rect>? boxes,
    CvBoxOrigin? boxOrigin,
    double? redrawnScale,
    required VoidCallback onAnalysisRequested,
  }) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: kAnalyseRoute),
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: AnalysingScreen(
          boxes: boxes,
          boxOrigin: boxOrigin,
          redrawnScale: redrawnScale,
          onAnalysisRequested: onAnalysisRequested,
        ),
      ),
    ));
  }

  static const String title = 'Analysing';
  static const String stepLabel = 'Analyse';
  static const String heading = 'Analysing your photo';
  static const String outlineStep = 'Finding the wound outline';
  static const String saveStep = 'Measuring and saving your check';
  static const String waitNote = 'This can take up to a minute.';
  static const String photoLabel = 'Your photo';

  static const String warningTitle = 'Check the scale';
  static const String warningMessage =
      'The scale looks different from your last check of this wound. If the reference line is off, the size will be wrong.';
  static const String redrawLabel = 'Redraw reference line';
  static const String saveAnywayLabel = 'Save anyway';

  static const String tryAgainLabel = 'Try again';
  static const String retakeLabel = 'Retake photo';
  static const String redrawBoxLabel = 'Redraw the box';
  static const String homeLabel = 'Back to home';

  static const String reviewReadyTitle = 'Analysis finished';
  static const String reviewReadyMessage = 'Check the results and confirm each value before saving.';
  static const String reviewLabel = 'Review assessment';

  /// Title and message for each failure (decision AU). Never raw errors.
  static const Map<UploadFailure, (String, String)> failureCopy = {
    UploadFailure.noConnection: ("We couldn't reach the analysis service", 'Check your connection and try again.'),
    UploadFailure.timedOut: (
      'Analysis is taking too long',
      'The service may be starting up. Try again in a minute.',
    ),
    UploadFailure.rejected: (
      "We couldn't analyse this photo",
      'Try again. If it keeps happening, retake the photo.',
    ),
    UploadFailure.noWound: (
      "We couldn't find a wound inside the box",
      'Try drawing the box a little larger around the wound.',
    ),
    UploadFailure.savingFailed: ("Your photo was analysed but couldn't be saved", 'Try again.'),
    UploadFailure.boxOutsidePhoto: ("The box isn't over the photo", 'Draw the box over the wound in the photo.'),
    UploadFailure.signedOut: ('Please sign in again', 'Your session has ended. Sign in again, then retry.'),
    UploadFailure.serviceUnavailable: ("The analysis service isn't ready", 'Try again in a minute.'),
    UploadFailure.assessmentNotSaved: (
      "Your check was saved, but its T.I.M.E. assessment wasn't",
      'Try again to save the assessment. The check itself is already saved.',
    ),
    UploadFailure.unexpected: ('Something went wrong', 'Try again.'),
  };

  @override
  State<AnalysingScreen> createState() => _AnalysingScreenState();
}

class _AnalysingScreenState extends State<AnalysingScreen> {
  late final UploadBloc _bloc = context.read<UploadBloc>();

  /// True once the bloc has answered this screen's request: until then an
  /// older state (e.g. a previous error) isn't shown.
  bool _live = false;

  bool _warningOpen = false;
  bool _reviewOpen = false;

  Future<void> _openReview() async {
    if (_reviewOpen) return;
    _reviewOpen = true;
    await TimeReviewScreen.open(context, _bloc);
    _reviewOpen = false;
  }

  @override
  void initState() {
    super.initState();
    final boxes = widget.boxes;
    if (boxes != null) {
      _bloc.add(UploadSaved(boxes, origin: widget.boxOrigin));
    } else {
      _bloc.add(UploadScaleRedrawConfirmed(widget.redrawnScale!));
    }
  }

  bool _busy(UploadState s) =>
      !_live ||
      s.status == UploadStatus.saving ||
      s.status == UploadStatus.scaleWarning ||
      s.status == UploadStatus.redrawingScale ||
      s.status == UploadStatus.success;

  Future<void> _showWarning() async {
    if (_warningOpen) return;
    _warningOpen = true;
    final redraw = await showAppDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false, // a choice is needed (Android back too)
        child: AppDialog(
          title: AnalysingScreen.warningTitle,
          message: AnalysingScreen.warningMessage,
          primaryAction: AppButton(
            label: AnalysingScreen.redrawLabel,
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
          secondaryAction: AppButton(
            label: AnalysingScreen.saveAnywayLabel,
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
        ),
      ),
    );
    _warningOpen = false;
    _bloc.add(redraw == true ? const UploadScaleRedrawRequested() : const UploadScaleWarningAccepted());
  }

  void _onState(BuildContext context, UploadState state) {
    if (!_live) setState(() => _live = true);
    switch (state.status) {
      case UploadStatus.success:
        widget.onAnalysisRequested();
      case UploadStatus.scaleWarning:
        _showWarning();
      case UploadStatus.reviewing:
        _openReview();
      case UploadStatus.redrawingScale:
        // Back to Set scale with the AI result held.
        Navigator.of(context).popUntil((r) => r.settings.name == kSetScaleRoute || r.isFirst);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<UploadBloc, UploadState>(
      listener: _onState,
      builder: (context, state) {
        final busy = _busy(state);
        final failure = state.status == UploadStatus.error ? (state.failure ?? UploadFailure.unexpected) : null;
        return PopScope(
          canPop: !busy,
          child: Scaffold(
            appBar: busy
                ? const AppTopBar.title(title: AnalysingScreen.title)
                : const AppTopBar.detail(title: AnalysingScreen.title, actions: [UploadCloseButton()]),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.pageMargin),
                children: [
                  const StepProgressHeader(step: 4, totalSteps: 4, stepLabel: AnalysingScreen.stepLabel),
                  const SizedBox(height: AppSpacing.lg),
                  if (failure != null)
                    ..._error(context, failure)
                  else if (state.status == UploadStatus.reviewing)
                    ..._reviewReady()
                  else
                    ..._progress(state),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _progress(UploadState state) {
    final saving = state.phase == UploadPhase.saving || state.status == UploadStatus.success;
    final file = state.imageFile;
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (file != null) ...[
              Center(
                child: SizedBox(
                  width: 160,
                  child: WoundImageFrame(
                    image: FileImage(file),
                    fit: BoxFit.cover,
                    aspectRatio: 1,
                    semanticLabel: AnalysingScreen.photoLabel,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              AnalysingScreen.heading,
              textAlign: TextAlign.center,
              style: AppTypography.headlineSm.copyWith(color: AppColors.textHeading),
            ),
            const SizedBox(height: AppSpacing.md),
            ProcessingStepList(steps: [
              ProcessingStep(
                label: AnalysingScreen.outlineStep,
                state: saving || state.status == UploadStatus.scaleWarning
                    ? ProcessingStepState.done
                    : ProcessingStepState.active,
              ),
              ProcessingStep(
                label: AnalysingScreen.saveStep,
                state: saving ? ProcessingStepState.active : ProcessingStepState.pending,
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
            Text(
              AnalysingScreen.waitNote,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMd.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.smd),
      const InfoBanner(message: kAiMeasuredCaption, layout: InfoBannerLayout.caption),
    ];
  }

  /// Back from the review without saving: reopen it, or go back and redraw.
  List<Widget> _reviewReady() => [
        const InfoBanner(
          tone: InfoBannerTone.success,
          title: AnalysingScreen.reviewReadyTitle,
          message: AnalysingScreen.reviewReadyMessage,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(label: AnalysingScreen.reviewLabel, onPressed: _openReview),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: AnalysingScreen.redrawBoxLabel,
          variant: AppButtonVariant.text,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ];

  List<Widget> _error(BuildContext context, UploadFailure failure) {
    final (title, message) = AnalysingScreen.failureCopy[failure]!;
    final fromMark = widget.boxes != null;

    void tryAgain() => _bloc.add(const UploadRetryRequested());
    void retake() {
      _bloc.add(const UploadRetakeRequested());
      Navigator.of(context).popUntil((r) => r.settings.name == kUploadFlowRoute || r.isFirst);
    }

    void redrawBox() => Navigator.of(context).pop(); // back to Mark, boxes kept
    void home() => Navigator.of(context).popUntil((r) => r.isFirst);

    final actions = <(String, VoidCallback)>[
      ...switch (failure) {
        UploadFailure.noConnection ||
        UploadFailure.timedOut ||
        UploadFailure.savingFailed ||
        UploadFailure.serviceUnavailable ||
        UploadFailure.signedOut ||
        UploadFailure.assessmentNotSaved ||
        UploadFailure.unexpected =>
          [(AnalysingScreen.tryAgainLabel, tryAgain)],
        UploadFailure.rejected => [(AnalysingScreen.tryAgainLabel, tryAgain), (AnalysingScreen.retakeLabel, retake)],
        UploadFailure.noWound => [
            if (fromMark) (AnalysingScreen.redrawBoxLabel, redrawBox),
            (AnalysingScreen.retakeLabel, retake),
          ],
        UploadFailure.boxOutsidePhoto => [
            if (fromMark) (AnalysingScreen.redrawBoxLabel, redrawBox),
            (AnalysingScreen.retakeLabel, retake),
          ],
      },
      (AnalysingScreen.homeLabel, home),
    ];

    return [
      StateView(kind: StateViewKind.error, title: title, message: message),
      const SizedBox(height: AppSpacing.lg),
      for (var i = 0; i < actions.length; i++) ...[
        if (i > 0) const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: actions[i].$1,
          variant: i == 0
              ? AppButtonVariant.primary
              : (i == actions.length - 1 ? AppButtonVariant.text : AppButtonVariant.secondary),
          onPressed: actions[i].$2,
        ),
      ],
    ];
  }
}
