import 'dart:typed_data';

import 'tissue_composition.dart';

class InferenceResult {
  final Uint8List overlayBytes;
  final Uint8List maskBytes;
  final Uint8List tissueBytes;
  final List<double> scores;
  final TissueComposition? tissueComposition;

  InferenceResult({
    required this.overlayBytes,
    required this.maskBytes,
    required this.tissueBytes,
    required this.scores,
    this.tissueComposition,
  });
}