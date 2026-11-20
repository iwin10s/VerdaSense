// HTTP client for the unified VerdaSense CV API (verdasense.cv.v1).
//
//   POST /v1/cv/detect   photo -> YOLO suggestion only
//   POST /v1/cv/analyze  photo + the box the user confirmed -> segmentation,
//                        tissue and IME (YOLO is not run again)
//
// Every request carries the user's current Supabase access token. The token
// is never logged or stored here. One attempt per call: no silent retries.

import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'cv_analysis.dart';

/// Returns the current access token, refreshing an expired session first.
/// Null when nobody is signed in.
typedef AccessTokenProvider = Future<String?> Function();

/// Why a CV call failed before a verdasense.cv.v1 result could be read.
enum CvApiErrorKind {
  /// No signed-in session (no token to send).
  notSignedIn,

  /// The backend rejected the token (HTTP 401).
  unauthorized,

  /// The backend couldn't check the token or is misconfigured (HTTP 503).
  serviceUnavailable,

  /// Couldn't connect (backend not started, wrong address, no network).
  connection,

  /// No answer within the time limit.
  timeout,

  /// The backend refused the request as invalid (HTTP 4xx), see [CvApiException.code].
  badRequest,

  /// Anything else: unexpected status or a body that isn't verdasense.cv.v1.
  badResponse,
}

class CvApiException implements Exception {
  final CvApiErrorKind kind;
  final int? statusCode;

  /// The backend's stable error code (e.g. `orientation_mismatch`), if any.
  final String? code;
  final String message;

  const CvApiException(this.kind, this.message, {this.statusCode, this.code});

  @override
  String toString() => 'CvApiException(${kind.name}${code == null ? '' : ', $code'}): $message';
}

/// How the analysed box was chosen.
enum CvBoxOrigin {
  /// The YOLO suggestion, accepted unchanged by the user.
  yoloConfirmed('yolo_confirmed'),

  /// Drawn, moved or resized by the user.
  userDrawn('user_drawn');

  const CvBoxOrigin(this.wire);
  final String wire;
}

/// A parsed response and how long the whole HTTP round trip took on the
/// device (upload + backend + download).
class CvCallResult {
  final CvAnalysisResult result;
  final Duration elapsed;
  const CvCallResult(this.result, this.elapsed);
}

class CvAnalysisClient {
  CvAnalysisClient({
    required this.baseUrl,
    required AccessTokenProvider accessToken,
    http.Client? httpClient,
    this.timeout = const Duration(minutes: 3),
  })  : _token = accessToken,
        _http = httpClient ?? http.Client();

  /// e.g. `http://10.0.2.2:8010` for the Android emulator (development only).
  final Uri baseUrl;
  final Duration timeout;
  final AccessTokenProvider _token;
  final http.Client _http;

  /// Step 1: YOLO only.
  Future<CvCallResult> detect(File image, {String? clientRequestId}) => _send(
        'detect',
        image,
        {if (clientRequestId != null) 'client_request_id': clientRequestId},
      );

  /// Step 2: the confirmed box. [box] is in pixels of the image as the app
  /// decodes it (EXIF orientation applied); its image size is sent as
  /// `coord_image_width/height` so the backend can map it exactly.
  Future<CvCallResult> analyze(
    File image, {
    required PixelBox box,
    required CvBoxOrigin origin,
    String? detectRequestId,
    double? pixelsPerCm,
    String? clientRequestId,
  }) {
    if (!box.isValid) {
      throw const CvApiException(CvApiErrorKind.badRequest, 'The box is empty or outside the photo.',
          code: 'invalid_bbox');
    }
    return _send('analyze', image, {
      'bbox_xyxy': jsonEncode(box.toXyxy()),
      'coord_image_width': _num(box.imageWidth),
      'coord_image_height': _num(box.imageHeight),
      'box_origin': origin.wire,
      if (detectRequestId != null) 'detect_request_id': detectRequestId,
      if (pixelsPerCm != null) 'pixels_per_cm': _num(pixelsPerCm),
      if (clientRequestId != null) 'client_request_id': clientRequestId,
    });
  }

  static String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  static MediaType _mediaType(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return MediaType('image', 'png');
    if (p.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  Future<CvCallResult> _send(String route, File image, Map<String, String> fields) async {
    final token = await _token();
    if (token == null || token.isEmpty) {
      throw const CvApiException(CvApiErrorKind.notSignedIn, 'Sign in again to analyse photos.');
    }
    final request = http.MultipartRequest('POST', baseUrl.resolve('/v1/cv/$route'))
      ..headers['Authorization'] = 'Bearer $token'
      ..fields.addAll(fields)
      ..files.add(await http.MultipartFile.fromPath('file', image.path, contentType: _mediaType(image.path)));
    final watch = Stopwatch()..start();
    http.Response response;
    try {
      response = await http.Response.fromStream(await _http.send(request).timeout(timeout)).timeout(timeout);
    } on TimeoutException {
      throw const CvApiException(CvApiErrorKind.timeout, 'The analysis service took too long.');
    } on SocketException catch (e) {
      throw CvApiException(CvApiErrorKind.connection, 'Could not reach the analysis service (${e.osError?.message ?? e.message}).');
    } on http.ClientException catch (e) {
      throw CvApiException(CvApiErrorKind.connection, 'Could not reach the analysis service (${e.message}).');
    }
    watch.stop();

    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map) body = Map<String, dynamic>.from(decoded);
    } catch (_) {
      body = null;
    }
    final error = body?['error'] is Map ? Map<String, dynamic>.from(body!['error'] as Map) : null;
    final code = error?['code'] as String?;
    final message = (error?['message'] as String?) ?? 'HTTP ${response.statusCode}';
    developer.log('cv $route HTTP ${response.statusCode} in ${watch.elapsedMilliseconds} ms'
        '${body?['request_id'] != null ? ' request_id=${body!['request_id']}' : ''}${code != null ? ' code=$code' : ''}');

    if (response.statusCode == 200 && body != null) {
      try {
        return CvCallResult(CvAnalysisResult.fromJson(body), watch.elapsed);
      } on CvContractException catch (e) {
        throw CvApiException(CvApiErrorKind.badResponse, e.message, statusCode: 200);
      }
    }
    final kind = switch (response.statusCode) {
      401 => CvApiErrorKind.unauthorized,
      503 => CvApiErrorKind.serviceUnavailable,
      >= 400 && < 500 => CvApiErrorKind.badRequest,
      _ => CvApiErrorKind.badResponse,
    };
    throw CvApiException(kind, message, statusCode: response.statusCode, code: code);
  }

  void close() => _http.close();
}
