import 'dart:typed_data';

class InferenceResult {
  final Uint8List overlayBytes;
  final Uint8List maskBytes;
  final Uint8List tissueBytes;
  final List<double> scores;

  InferenceResult({
    required this.overlayBytes,
    required this.maskBytes,
    required this.tissueBytes,
    required this.scores,
  });
}