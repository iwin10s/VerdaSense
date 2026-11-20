// Adapts a verdasense.cv.v1 /analyze result to the existing InferenceResult,
// so the existing save flow (Storage images + `wounds` row) and history keep
// working unchanged.
//
// - Only an accepted mask (segmentation ok + mask_accepted) is usable; the
//   legacy 0.80 MobileSAM score rule is not used.
// - Mask area is converted from the backend's analysed-image pixels to the
//   app's decoded-image pixels (the backend may downscale large photos), so
//   history's `total_pixels / pixelsPerCm²` stays correct.
// - Tissue percentages are passed through unchanged and only when all three
//   are present; `best_k` / `unclassified_pixels` are not in v1 and stay null.

import 'dart:convert';
import 'dart:typed_data';

import '../models/inference_results.dart';
import '../models/tissue_composition.dart';
import 'cv_analysis.dart';

/// Why an /analyze result can't be saved as a wound check.
enum CvUnusableReason {
  /// MobileSAM ran but its outline was not accepted.
  outlineRejected,

  /// Segmentation unavailable, failed or skipped.
  segmentationUnavailable,

  /// The response lacks the overlay, mask or tissue images.
  imagesMissing,

  /// The analysed image size is missing or doesn't match the app's photo.
  imageSizeMismatch,
}

class CvUnusableResult implements Exception {
  final CvUnusableReason reason;
  const CvUnusableResult(this.reason);
  @override
  String toString() => 'CvUnusableResult(${reason.name})';
}

class CvInferenceAdapter {
  const CvInferenceAdapter._();

  /// [appImageWidth]/[appImageHeight]: the photo as the app decodes it (the
  /// space its boxes and pixelsPerCm are measured in).
  static InferenceResult toInferenceResult(
    CvAnalysisResult r, {
    required double appImageWidth,
    required double appImageHeight,
  }) {
    final seg = r.segmentation;
    if (seg == null || seg.status != CvStageStatus.ok) {
      throw CvUnusableResult(seg?.status == CvStageStatus.rejected
          ? CvUnusableReason.outlineRejected
          : CvUnusableReason.segmentationUnavailable);
    }
    if (seg.maskAccepted != true) throw const CvUnusableResult(CvUnusableReason.outlineRejected);

    final overlay = _bytes(seg.overlay), mask = _bytes(seg.mask), tissue = _bytes(seg.tissueMap);
    if (overlay == null || mask == null || tissue == null) {
      throw const CvUnusableResult(CvUnusableReason.imagesMissing);
    }
    final w = r.imageWidth, h = r.imageHeight;
    if (w == null || h == null || w <= 0 || h <= 0 || !_sameAspect(w, h, appImageWidth, appImageHeight)) {
      throw const CvUnusableResult(CvUnusableReason.imageSizeMismatch);
    }

    final t = r.tissue;
    TissueComposition? composition;
    if (t != null && t.status == CvStageStatus.ok && t.isComplete && seg.areaPx != null) {
      composition = TissueComposition(
        granulationPercent: t.granulationPct!,
        sloughPercent: t.sloughPct!,
        necroticPercent: t.necroticPct!,
        bestK: null,
        unclassifiedPixels: null,
        totalPixels: maskPixelsInAppImage(seg.areaPx!, w, h, appImageWidth, appImageHeight),
      );
    }
    return InferenceResult(
      overlayBytes: overlay,
      maskBytes: mask,
      tissueBytes: tissue,
      scores: [if (seg.maskQualityScore != null) seg.maskQualityScore!],
      tissueComposition: composition,
    );
  }

  /// Mask pixel count rescaled from the analysed image (w×h) to the app's
  /// decoded image: area scales with the product of both axis ratios.
  static int maskPixelsInAppImage(int areaPx, double w, double h, double appW, double appH) =>
      (areaPx * (appW / w) * (appH / h)).round();

  static bool _sameAspect(double w, double h, double appW, double appH) =>
      ((w / h) - (appW / appH)).abs() <= 0.01 * (appW / appH);

  static Uint8List? _bytes(CvImageRef? ref) {
    final b64 = ref?.base64;
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } on FormatException {
      return null;
    }
  }
}
