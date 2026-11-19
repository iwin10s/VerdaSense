// Unified CV analysis contract (verdasense.cv.v1), mobile side.
//
// The researcher-controlled backend calls the CV Spaces and returns this one
// shape; the app never parses Space-specific Gradio/FastAPI output here.
// See docs/P2A_UNIFIED_CV_CONTRACT.md.
//
// Rules kept by this parser:
// - a missing value is null, never 0;
// - detection, mask-quality, tissue-cluster and IME confidences are separate
//   fields with their own meaning and are never compared with each other;
// - an unknown status is treated as failed, never as ok.

import '../models/bbox.dart';

/// Contract identifier this parser understands.
const String kCvContractVersion = 'verdasense.cv.v1';

/// Overall result of one analysis request.
enum CvOverallStatus { complete, partial, failed }

/// Result of one pipeline stage.
enum CvStageStatus {
  /// Ran and produced a usable result.
  ok,

  /// Ran, but the result was rejected (e.g. mask quality below threshold).
  rejected,

  /// The service or model was unreachable or not loaded.
  unavailable,

  /// Ran and errored.
  failed,

  /// Not run because an earlier stage did not produce what it needs.
  skipped,

  /// The client did not ask for this stage.
  notRequested,
}

CvOverallStatus _overall(Object? raw) => switch (raw) {
      'complete' => CvOverallStatus.complete,
      'partial' => CvOverallStatus.partial,
      _ => CvOverallStatus.failed,
    };

CvStageStatus _stage(Object? raw) => switch (raw) {
      'ok' => CvStageStatus.ok,
      'rejected' => CvStageStatus.rejected,
      'unavailable' => CvStageStatus.unavailable,
      'skipped' => CvStageStatus.skipped,
      'not_requested' => CvStageStatus.notRequested,
      _ => CvStageStatus.failed,
    };

/// A finite number, else null. Booleans and strings are not numbers.
double? _num(Object? v) => (v is num && v.isFinite) ? v.toDouble() : null;

int? _int(Object? v) => (v is int) ? v : null;

String? _str(Object? v) => v is String ? v : null;

Map<String, dynamic>? _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

/// Thrown when the payload is not a verdasense.cv.v1 response at all.
class CvContractException implements Exception {
  final String message;
  const CvContractException(this.message);
  @override
  String toString() => 'CvContractException: $message';
}

/// Axis-aligned box `[x1, y1, x2, y2]` in pixels of one stated image size.
///
/// The size travels with the box so a box is never silently applied to an
/// image of a different resolution or orientation.
class PixelBox {
  final double x1, y1, x2, y2;

  /// Width/height of the image these pixels refer to.
  final double imageWidth, imageHeight;

  const PixelBox({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.imageWidth,
    required this.imageHeight,
  });

  /// From the app's COCO-style model (`x, y, width, height`).
  factory PixelBox.fromCoco(BoundingBoxModel box, {required double imageWidth, required double imageHeight}) =>
      PixelBox(
        x1: box.x,
        y1: box.y,
        x2: box.x + box.width,
        y2: box.y + box.height,
        imageWidth: imageWidth,
        imageHeight: imageHeight,
      );

  double get width => x2 - x1;
  double get height => y2 - y1;

  /// Pascal VOC list, as the CV services expect.
  List<double> toXyxy() => [x1, y1, x2, y2];

  /// True when the box has positive area and lies inside its image.
  bool get isValid =>
      x2 > x1 && y2 > y1 && x1 >= 0 && y1 >= 0 && x2 <= imageWidth && y2 <= imageHeight;

  /// Same region expressed in pixels of an image of another size (e.g. the
  /// backend downscaled the photo). Orientation must already match.
  PixelBox scaledTo(double width, double height) {
    final sx = width / imageWidth, sy = height / imageHeight;
    return PixelBox(
      x1: x1 * sx,
      y1: y1 * sy,
      x2: x2 * sx,
      y2: y2 * sy,
      imageWidth: width,
      imageHeight: height,
    );
  }

  static PixelBox? tryParse(Object? xyxy, {required double? imageWidth, required double? imageHeight}) {
    if (xyxy is! List || xyxy.length != 4 || imageWidth == null || imageHeight == null) return null;
    final v = xyxy.map(_num).toList();
    if (v.any((e) => e == null)) return null;
    final box = PixelBox(
      x1: v[0]!,
      y1: v[1]!,
      x2: v[2]!,
      y2: v[3]!,
      imageWidth: imageWidth,
      imageHeight: imageHeight,
    );
    return box.isValid ? box : null;
  }
}

/// Wound detection (YOLO) or a user-drawn box.
class CvDetection {
  final CvStageStatus status;

  /// `model` (YOLO suggestion) or `user` (drawn/confirmed in the app).
  final String? boxSource;

  /// YOLO box confidence (0–1). Null for a user-drawn box. Not comparable
  /// with mask quality or IME confidences.
  final double? confidence;
  final String? confidenceKind;
  final PixelBox? box;

  const CvDetection({
    required this.status,
    this.boxSource,
    this.confidence,
    this.confidenceKind,
    this.box,
  });

  factory CvDetection.fromJson(Map<String, dynamic> j, {required double? imageWidth, required double? imageHeight}) =>
      CvDetection(
        status: _stage(j['status']),
        boxSource: _str(j['box_source']),
        confidence: _num(j['confidence']),
        confidenceKind: _str(j['confidence_kind']),
        box: PixelBox.tryParse(j['bbox_xyxy'], imageWidth: imageWidth, imageHeight: imageHeight),
      );
}

/// One returned image (overlay, mask or tissue map).
class CvImageRef {
  final String? url;
  final String? base64;
  final String? mime;
  const CvImageRef({this.url, this.base64, this.mime});

  static CvImageRef? tryParse(Object? raw) {
    final j = _map(raw);
    if (j == null) return null;
    final ref = CvImageRef(url: _str(j['url']), base64: _str(j['b64']), mime: _str(j['mime']));
    return (ref.url == null && ref.base64 == null) ? null : ref;
  }
}

/// MobileSAM segmentation.
class CvSegmentation {
  final CvStageStatus status;

  /// MobileSAM predicted-IoU (mask quality, 0–1). Not a detection confidence.
  final double? maskQualityScore;
  final String? scoreKind;
  final bool? maskAccepted;

  /// The service's own acceptance threshold (model/service specific).
  final double? acceptanceThreshold;
  final int? areaPx;
  final double? areaCm2;
  final CvImageRef? overlay, mask, tissueMap;

  const CvSegmentation({
    required this.status,
    this.maskQualityScore,
    this.scoreKind,
    this.maskAccepted,
    this.acceptanceThreshold,
    this.areaPx,
    this.areaCm2,
    this.overlay,
    this.mask,
    this.tissueMap,
  });

  factory CvSegmentation.fromJson(Map<String, dynamic> j) {
    final images = _map(j['images']) ?? const {};
    return CvSegmentation(
      status: _stage(j['status']),
      maskQualityScore: _num(j['mask_quality_score']),
      scoreKind: _str(j['score_kind']),
      maskAccepted: j['mask_accepted'] is bool ? j['mask_accepted'] as bool : null,
      acceptanceThreshold: _num(j['acceptance_threshold']),
      areaPx: _int(j['area_px']),
      areaCm2: _num(j['area_cm2']),
      overlay: CvImageRef.tryParse(images['overlay']),
      mask: CvImageRef.tryParse(images['mask']),
      tissueMap: CvImageRef.tryParse(images['tissue_map']),
    );
  }
}

/// Colour-cluster tissue estimate inside the wound mask.
class CvTissue {
  final CvStageStatus status;

  /// Each null when the service did not report it. Never defaulted to 0.
  final double? necroticPct, sloughPct, granulationPct;

  /// What the percentages are relative to, as reported (e.g.
  /// `classified_wound_pixels`).
  final String? denominator;

  /// K-means silhouette score: cluster separation, not clinical certainty.
  final double? clusterQuality;

  const CvTissue({
    required this.status,
    this.necroticPct,
    this.sloughPct,
    this.granulationPct,
    this.denominator,
    this.clusterQuality,
  });

  factory CvTissue.fromJson(Map<String, dynamic> j) => CvTissue(
        status: _stage(j['status']),
        necroticPct: _pct(j['necrotic_pct']),
        sloughPct: _pct(j['slough_pct']),
        granulationPct: _pct(j['granulation_pct']),
        denominator: _str(j['denominator']),
        clusterQuality: _num(j['cluster_quality']),
      );

  static double? _pct(Object? v) {
    final n = _num(v);
    return (n != null && n >= 0 && n <= 100) ? n : null;
  }

  /// All three values present.
  bool get isComplete => necroticPct != null && sloughPct != null && granulationPct != null;

  /// Sum of the three, or null when any is missing.
  double? get total => isComplete ? necroticPct! + sloughPct! + granulationPct! : null;
}

/// One IME axis (infection, moisture or edge).
class CvImeAxis {
  /// Model output label, verbatim (e.g. `Non-Infected`).
  final String? rawLabel;

  /// Backend-mapped V6 label, or null when there is no mapping.
  final String? v6Label;

  /// Temperature-scaled softmax maximum for this axis (0–1). Not a detection
  /// or mask-quality score.
  final double? confidence;

  /// Identifier of the backend mapping table used.
  final String? mappingId;

  /// Always false until a clinical review approves the mapping.
  final bool mappingClinicallyVerified;

  const CvImeAxis({
    this.rawLabel,
    this.v6Label,
    this.confidence,
    this.mappingId,
    this.mappingClinicallyVerified = false,
  });

  static CvImeAxis? tryParse(Object? raw) {
    final j = _map(raw);
    if (j == null) return null;
    return CvImeAxis(
      rawLabel: _str(j['raw_label']),
      v6Label: _str(j['v6_label']),
      confidence: _num(j['confidence']),
      mappingId: _str(j['mapping_id']),
      mappingClinicallyVerified: j['mapping_clinically_verified'] == true,
    );
  }
}

/// IME-Net infection / moisture / edge.
class CvIme {
  final CvStageStatus status;
  final CvImeAxis? infection, moisture, edge;

  /// Which mask IME used (TIMENet runs its own MobileSAM).
  final String? maskSource;

  const CvIme({required this.status, this.infection, this.moisture, this.edge, this.maskSource});

  factory CvIme.fromJson(Map<String, dynamic> j) => CvIme(
        status: _stage(j['status']),
        infection: CvImeAxis.tryParse(j['infection']),
        moisture: CvImeAxis.tryParse(j['moisture']),
        edge: CvImeAxis.tryParse(j['edge']),
        maskSource: _str(j['mask_source']),
      );
}

/// Model identity reported for one stage.
class CvModelInfo {
  final String stage, service;
  final String? revision, weightsSha256;
  const CvModelInfo({required this.stage, required this.service, this.revision, this.weightsSha256});
}

/// Stage error.
class CvError {
  final String code, message;
  const CvError(this.code, this.message);
}

/// One verdasense.cv.v1 response.
class CvAnalysisResult {
  final String requestId;
  final CvOverallStatus status;
  final double? imageWidth, imageHeight;
  final CvDetection? detection;
  final CvSegmentation? segmentation;
  final CvTissue? tissue;
  final CvIme? ime;
  final List<CvModelInfo> models;
  final Map<String, double> timingsMs;

  /// Outputs the pipeline could not provide (e.g. `edge:rolled_undermined`).
  final List<String> missing;
  final List<String> warnings;
  final CvError? error;

  const CvAnalysisResult({
    required this.requestId,
    required this.status,
    this.imageWidth,
    this.imageHeight,
    this.detection,
    this.segmentation,
    this.tissue,
    this.ime,
    this.models = const [],
    this.timingsMs = const {},
    this.missing = const [],
    this.warnings = const [],
    this.error,
  });

  /// Parses a response; throws [CvContractException] if it is not v1.
  factory CvAnalysisResult.fromJson(Map<String, dynamic> j) {
    if (j['contract_version'] != kCvContractVersion) {
      throw CvContractException('Unsupported contract_version: ${j['contract_version']}');
    }
    final requestId = _str(j['request_id']);
    if (requestId == null || requestId.isEmpty) {
      throw const CvContractException('Missing request_id');
    }
    final image = _map(j['image']) ?? const {};
    final w = _num(image['width']), h = _num(image['height']);
    final det = _map(j['detection']);
    final seg = _map(j['segmentation']);
    final tis = _map(j['tissue']);
    final ime = _map(j['ime']);
    final err = _map(j['error']);
    final timings = _map(j['timings_ms']) ?? const {};
    return CvAnalysisResult(
      requestId: requestId,
      status: _overall(j['status']),
      imageWidth: w,
      imageHeight: h,
      detection: det == null ? null : CvDetection.fromJson(det, imageWidth: w, imageHeight: h),
      segmentation: seg == null ? null : CvSegmentation.fromJson(seg),
      tissue: tis == null ? null : CvTissue.fromJson(tis),
      ime: ime == null ? null : CvIme.fromJson(ime),
      models: [
        for (final m in (j['models'] is List ? j['models'] as List : const []))
          if (_map(m) case final mm? when _str(mm['stage']) != null && _str(mm['service']) != null)
            CvModelInfo(
              stage: mm['stage'] as String,
              service: mm['service'] as String,
              revision: _str(mm['revision']),
              weightsSha256: _str(mm['weights_sha256']),
            ),
      ],
      timingsMs: {
        for (final e in timings.entries)
          if (_num(e.value) != null) e.key: _num(e.value)!,
      },
      missing: [for (final m in (j['missing'] is List ? j['missing'] as List : const [])) if (m is String) m],
      warnings: [for (final m in (j['warnings'] is List ? j['warnings'] as List : const [])) if (m is String) m],
      error: err == null ? null : CvError(_str(err['code']) ?? 'unknown', _str(err['message']) ?? ''),
    );
  }
}
