import 'dart:convert';

/// Colour-based tissue composition estimate returned by the segmentation
/// service (`tissue_stats`). Percentages are 0–100 and relative to classified
/// pixels only.
class TissueComposition {
  final double granulationPercent;
  final double sloughPercent;
  final double necroticPercent;
  /// K-means cluster count and unclassified pixel count, as reported by the
  /// legacy Space. Null when the source does not report them (the unified
  /// verdasense.cv.v1 response has neither); never invented.
  final int? bestK;
  final int? unclassifiedPixels;
  final int totalPixels;

  const TissueComposition({
    required this.granulationPercent,
    required this.sloughPercent,
    required this.necroticPercent,
    required this.bestK,
    required this.unclassifiedPixels,
    required this.totalPixels,
  });

  /// Parses the `tissue_stats` shape:
  /// `{"total_pixels", "unclassified_pixels", "best_k",
  ///   "tissues": {"granulation": {"pixels", "percent"}, "slough": {...}, "necrotic": {...}}}`
  ///
  /// Throws if required fields are missing or of the wrong type.
  factory TissueComposition.fromJson(Map<String, dynamic> json) {
    final tissues = Map<String, dynamic>.from(json['tissues'] as Map);

    double percentOf(String key) {
      final entry = tissues[key];
      if (entry == null) return 0;
      return ((entry as Map)['percent'] as num).toDouble();
    }

    return TissueComposition(
      granulationPercent: percentOf('granulation'),
      sloughPercent: percentOf('slough'),
      necroticPercent: percentOf('necrotic'),
      bestK: (json['best_k'] as num?)?.toInt(),
      unclassifiedPixels: (json['unclassified_pixels'] as num?)?.toInt(),
      totalPixels: (json['total_pixels'] as num).toInt(),
    );
  }

  /// Serialises back to the same shape as `tissue_stats` (pixel counts per
  /// tissue are not retained, so only `percent` is written).
  Map<String, dynamic> toJson() => {
        'total_pixels': totalPixels,
        'unclassified_pixels': unclassifiedPixels,
        'best_k': bestK,
        'tissues': {
          'granulation': {'percent': granulationPercent},
          'slough': {'percent': sloughPercent},
          'necrotic': {'percent': necroticPercent},
        },
      };

  /// Lenient parser: accepts a Map or a JSON string. Returns null for null or
  /// invalid input. Never throws.
  static TissueComposition? tryParse(Object? raw) {
    try {
      if (raw == null) return null;
      Object? decoded = raw;
      if (decoded is String) {
        if (decoded.trim().isEmpty) return null;
        decoded = jsonDecode(decoded);
      }
      if (decoded is! Map) return null;
      return TissueComposition.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() =>
      'TissueComposition(granulation: $granulationPercent, slough: $sloughPercent, '
      'necrotic: $necroticPercent, bestK: $bestK, unclassified: $unclassifiedPixels, '
      'total: $totalPixels)';
}
