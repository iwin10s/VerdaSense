part of 'upload_bloc.dart';

// Status of the upload flow.
/// `saving` covers the whole Analyse step (see [UploadPhase]);
/// `scaleWarning` waits for "Redraw reference line" / "Save anyway";
/// `redrawingScale` is back on Set scale with the AI result held.
enum UploadStatus { initial, loading, saving, success, error, scaleWarning, redrawingScale, reviewing }

/// Unified CV only: the automatic YOLO step on the Mark screen.
enum CvDetectStatus {
  /// Not started for this photo.
  idle,
  detecting,

  /// A box was suggested ([UploadState.suggestedBox]).
  suggested,

  /// YOLO ran and found no wound: the user draws the box.
  notFound,

  /// The call failed ([UploadState.detectFailure]); drawing still works.
  failed,
}

/// Which part of the Analyse step is running (status `saving`).
enum UploadPhase {
  /// Sending the photo and boxes to the Space, waiting for the outline.
  analysing,

  /// Writing the check (photo, images, measurements).
  saving,
}

/// Why the Analyse step failed (status `error`); screens show their own
/// copy, never the raw error (decision AU).
enum UploadFailure {
  /// Couldn't reach the Space.
  noConnection,

  /// The Space took too long or is starting up (sleeping).
  timedOut,

  /// The Space refused the request or returned no usable result.
  rejected,

  /// No wound found inside the box (confidence too low).
  noWound,

  /// Analysed, but saving the check failed (the AI result is held).
  savingFailed,

  /// Every box lies outside the photo (decision AK).
  boxOutsidePhoto,

  /// Unified CV: the session ended or the token was refused (sign in again).
  signedOut,

  /// Unified CV: the analysis service isn't ready (HTTP 503).
  serviceUnavailable,

  /// The check was saved, but its T.I.M.E. assessment wasn't (retry saves
  /// only the assessment, never a second check).
  assessmentNotSaved,

  /// Anything else.
  unexpected,
}

// Immutable state for the Upload flow.
// Every time it changes, a new instance is created
class UploadState extends Equatable {
  final UploadSource? source;           // camera or gallery
  final File? imageFile;                // actual wound image
  final List<Rect> boundingBoxes;       // all UI bounding boxes draw by user
  final UploadStatus status;            // tell UI what's going on (initial, loading, saving, etc)
  final String? errorMessage;           // used to show upload or logic errors
  final String? savedRecordId;          // Record ID returned from backend
  final double? uiImageWidth;           // width of image in UI
  final double? uiImageHeight;          // Height of image in UI
  final double? pixelsPerCm;
  final String? woundType;              // Category / label for the wound
  final List<String> categories;        // Available categories for selection

  /// While analysing / saving (status `saving`).
  final UploadPhase? phase;

  /// Set with status `error`.
  final UploadFailure? failure;

  /// The boxes in image pixels and the file name of the current analysis,
  /// kept so "Try again" re-sends the same inputs.
  final List<BoundingBoxModel>? pendingBoxes;
  final String? pendingImageName;

  /// The Space's result, kept until saved (save retry, scale redraw).
  final InferenceResult? pendingInference;

  // ---- Unified CV (verdasense.cv.v1) only.
  final CvDetectStatus detectStatus;
  final UploadFailure? detectFailure;

  /// The /detect response and the photo it belongs to.
  final CvAnalysisResult? detection;
  final String? detectedImagePath;

  /// The YOLO suggestion in decoded-image pixels (EXIF applied).
  final Rect? suggestedBox;

  /// The photo's decoded size: the pixel space of boxes and pixelsPerCm.
  final Size? decodedImageSize;

  /// How the analysed box was chosen.
  final CvBoxOrigin? boxOrigin;

  /// The /analyze response, kept for the T.I.M.E. review.
  final CvAnalysisResult? cvResult;

  /// The reviewed seven-field assessment the user confirmed.
  final TimeAssessmentDraft? assessment;

  /// `wounds.id` of the check saved in this flow (unified CV), so a retry
  /// links the assessment to it instead of saving the check again.
  final String? savedWoundId;

  /// The stored assessment, once saved.
  final TimeAssessmentRecord? savedAssessment;

  // final String? overlayUrl; 
  // final String? maskUrl;

  const UploadState({
    this.source,
    this.imageFile,
    this.boundingBoxes = const [],
    this.status = UploadStatus.initial,
    this.errorMessage,
    this.savedRecordId,
    this.uiImageWidth,
    this.uiImageHeight,
    this.pixelsPerCm,
    this.woundType,
    this.categories = const [],
    this.phase,
    this.failure,
    this.pendingBoxes,
    this.pendingImageName,
    this.pendingInference,
    this.detectStatus = CvDetectStatus.idle,
    this.detectFailure,
    this.detection,
    this.detectedImagePath,
    this.suggestedBox,
    this.decodedImageSize,
    this.boxOrigin,
    this.cvResult,
    this.assessment,
    this.savedWoundId,
    this.savedAssessment,
    // this.overlayUrl,
    // this.maskUrl,
  });

  const UploadState.initial() : this();

  // create a copy of the state with only the changed fields
  UploadState copyWith({
    UploadSource? source,
    File? imageFile,
    List<Rect>? boundingBoxes,
    UploadStatus? status,
    String? errorMessage,
    String? savedRecordId,
    double? uiImageWidth,
    double? uiImageHeight,
    double? pixelsPerCm,
    String? woundType,
    List<String>? categories,
    UploadPhase? Function()? phase,
    UploadFailure? Function()? failure,
    List<BoundingBoxModel>? Function()? pendingBoxes,
    String? Function()? pendingImageName,
    InferenceResult? Function()? pendingInference,
    CvDetectStatus? detectStatus,
    UploadFailure? Function()? detectFailure,
    CvAnalysisResult? Function()? detection,
    String? Function()? detectedImagePath,
    Rect? Function()? suggestedBox,
    Size? Function()? decodedImageSize,
    CvBoxOrigin? Function()? boxOrigin,
    CvAnalysisResult? Function()? cvResult,
    TimeAssessmentDraft? Function()? assessment,
    String? Function()? savedWoundId,
    TimeAssessmentRecord? Function()? savedAssessment,
    // String? overlayUrl,
    // String? maskUrl,
  }) {
    return UploadState(
      source: source ?? this.source,
      imageFile: imageFile ?? this.imageFile,
      boundingBoxes: boundingBoxes ?? this.boundingBoxes,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      savedRecordId: savedRecordId ?? this.savedRecordId,
      uiImageWidth: uiImageWidth ?? this.uiImageWidth,
      uiImageHeight: uiImageHeight ?? this.uiImageHeight, 
      pixelsPerCm: pixelsPerCm ?? this.pixelsPerCm,
      woundType: woundType ?? this.woundType,
      categories: categories ?? this.categories,
      phase: phase != null ? phase() : this.phase,
      failure: failure != null ? failure() : this.failure,
      pendingBoxes: pendingBoxes != null ? pendingBoxes() : this.pendingBoxes,
      pendingImageName: pendingImageName != null ? pendingImageName() : this.pendingImageName,
      pendingInference: pendingInference != null ? pendingInference() : this.pendingInference,
      detectStatus: detectStatus ?? this.detectStatus,
      detectFailure: detectFailure != null ? detectFailure() : this.detectFailure,
      detection: detection != null ? detection() : this.detection,
      detectedImagePath: detectedImagePath != null ? detectedImagePath() : this.detectedImagePath,
      suggestedBox: suggestedBox != null ? suggestedBox() : this.suggestedBox,
      decodedImageSize: decodedImageSize != null ? decodedImageSize() : this.decodedImageSize,
      boxOrigin: boxOrigin != null ? boxOrigin() : this.boxOrigin,
      cvResult: cvResult != null ? cvResult() : this.cvResult,
      assessment: assessment != null ? assessment() : this.assessment,
      savedWoundId: savedWoundId != null ? savedWoundId() : this.savedWoundId,
      savedAssessment: savedAssessment != null ? savedAssessment() : this.savedAssessment,
      // overlayUrl: overlayUrl ?? this.overlayUrl, 
      // maskUrl: maskUrl ?? this.maskUrl,
    );
  }

  @override
  List<Object?> get props => [
        source, imageFile?.path, boundingBoxes, status, errorMessage, savedRecordId, uiImageWidth, //
        uiImageHeight, pixelsPerCm, woundType, categories, phase, failure, pendingBoxes, pendingImageName,
        pendingInference, detectStatus, detectFailure, detection?.requestId, detectedImagePath, suggestedBox,
        decodedImageSize, boxOrigin, cvResult?.requestId, assessment, savedWoundId, savedAssessment?.id,
      ];
}
