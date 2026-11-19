// Client for the VerdaSense recommendation API (verdasense.recommendation.v1).
//
//   POST /v1/research/recommend         {"wound_id": "<uuid>"}
//   POST /v1/research/recommend/stream  {"wound_id": "<uuid>"[, "regenerate": true]}  (P4-C, server-sent events)
//
// The stream carries real backend stage events and ends with one event whose
// "result" is the same verdasense.recommendation.v1 response. It never carries
// unvalidated model text. The app never reconnects automatically: a retry is a
// new request, and the backend never starts a second paid generation for the
// same saved assessment unless the user explicitly asks to regenerate.
//
// The backend owns rules, retrieval, model and prompt; the app only sends the
// saved check id with the user's token and displays the structured result.
// Errors use the same kinds as the evidence API (EvidenceException).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../cv/cv_client.dart' show AccessTokenProvider;
import 'evidence_client.dart' show EvidenceErrorKind, EvidenceException;

/// What the backend actually produced. Only [complete] is a generated recommendation.
enum RecommendationStatus {
  complete,
  deterministicOnly,
  mockTest,
  safetyBlocked,
  insufficientInput,
  unavailable,
  unknown;

  static RecommendationStatus parse(Object? s) => switch (s) {
        'complete' => complete,
        'deterministic_only' => deterministicOnly,
        'mock_test' => mockTest,
        'safety_blocked' => safetyBlocked,
        'insufficient_input' => insufficientInput,
        'unavailable' => unavailable,
        _ => unknown,
      };
}

class DressingCategory {
  final String code, name;
  final List<String> citationRefs;
  const DressingCategory({required this.code, required this.name, this.citationRefs = const []});
}

class RecommendationSource {
  final String ref, sourceId, title, section;
  final Object? location;
  const RecommendationSource({required this.ref, required this.sourceId, required this.title, required this.section, this.location});

  String? get locationText {
    final l = location;
    if (l == null) return null;
    if (l is Map) {
      final parts = [for (final e in l.entries) if (e.value != null && '${e.value}'.isNotEmpty) '${e.key} ${e.value}'];
      return parts.isEmpty ? null : parts.join(', ').replaceAll('_', ' ');
    }
    final s = '$l';
    return s.isEmpty ? null : s;
  }
}

/// Optional P4-C cache metadata (absent from older backends).
class RecommendationCacheInfo {
  /// 'saved' (shown from the saved cache), 'new' (generated now and saved),
  /// 'new_unsaved', or 'none'.
  final String recommendation;
  final String? evidence;
  final DateTime? savedAt;
  final int savedVersions;
  final bool regenerateAvailable;
  final String? regenerateReason;

  const RecommendationCacheInfo({
    required this.recommendation,
    this.evidence,
    this.savedAt,
    this.savedVersions = 0,
    this.regenerateAvailable = false,
    this.regenerateReason,
  });

  bool get isSaved => recommendation == 'saved';

  static RecommendationCacheInfo? fromJson(Object? j) {
    if (j is! Map) return null;
    final regen = j['regenerate'] is Map ? j['regenerate'] as Map : const {};
    return RecommendationCacheInfo(
      recommendation: '${j['recommendation'] ?? 'none'}',
      evidence: j['evidence'] as String?,
      savedAt: j['saved_at'] is String ? DateTime.tryParse(j['saved_at'] as String) : null,
      savedVersions: j['saved_versions'] is int ? j['saved_versions'] as int : 0,
      regenerateAvailable: regen['available'] == true,
      regenerateReason: regen['reason'] as String?,
    );
  }
}

/// One server-sent stage event, or the final result ([result] non-null).
class RecommendationEvent {
  final String stage;
  final Map<String, dynamic> data;
  final RecommendationResult? result;
  const RecommendationEvent(this.stage, this.data, [this.result]);

  int? get sourceCount => data['source_count'] is int ? data['source_count'] as int : null;
  bool get cached => data['cached'] == true;
}

class RecommendationResult {
  final String requestId;
  final RecommendationStatus status;
  final bool generated;
  final List<DressingCategory> categories;
  final String? explanation;

  /// 'llm', 'deterministic', 'mock' or null.
  final String? explanationSource;
  final List<String> cautions;
  final String? referralMessage;
  final List<RecommendationSource> sources;
  final List<String> limitations;
  final Map<String, double> timingsMs;
  final Duration roundTrip;
  final RecommendationCacheInfo? cache;

  const RecommendationResult({
    required this.requestId,
    required this.status,
    required this.generated,
    required this.categories,
    required this.explanation,
    required this.explanationSource,
    required this.cautions,
    required this.referralMessage,
    required this.sources,
    required this.limitations,
    required this.timingsMs,
    required this.roundTrip,
    this.cache,
  });

  factory RecommendationResult.fromJson(Map<String, dynamic> j, Duration roundTrip) {
    if (j['contract_version'] != 'verdasense.recommendation.v1') {
      throw const EvidenceException(EvidenceErrorKind.badResponse, 'Not a verdasense.recommendation.v1 response.');
    }
    final rec = (j['recommendation'] as Map?)?.cast<String, dynamic>() ?? const {};
    final status = RecommendationStatus.parse(j['status']);
    return RecommendationResult(
      requestId: '${j['request_id']}',
      status: status,
      // Never trust "generated" without the matching status.
      generated: j['generated'] == true && status == RecommendationStatus.complete,
      categories: [
        for (final c in (rec['dressing_categories'] as List? ?? const []))
          if (c is Map)
            DressingCategory(
                code: '${c['code']}', name: '${c['name'] ?? c['code']}',
                citationRefs: [for (final r in (c['citation_refs'] as List? ?? const [])) '$r']),
      ],
      explanation: rec['explanation'] as String?,
      explanationSource: rec['explanation_source'] as String?,
      cautions: [for (final x in (rec['cautions'] as List? ?? const [])) '$x'],
      referralMessage: rec['referral_message'] as String?,
      sources: [
        for (final e in (j['evidence'] as List? ?? const []))
          if (e is Map)
            RecommendationSource(
                ref: '${e['ref']}', sourceId: '${e['source_id'] ?? ''}', title: '${e['title'] ?? ''}',
                section: '${e['section'] ?? ''}', location: e['location']),
      ],
      limitations: [for (final x in (j['limitations'] as List? ?? const [])) '$x'],
      timingsMs: {
        for (final e in ((j['timings_ms'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
      },
      roundTrip: roundTrip,
      cache: RecommendationCacheInfo.fromJson(j['cache']),
    );
  }
}

class RecommendationClient {
  final Uri baseUrl;
  final AccessTokenProvider accessToken;
  final http.Client _http;
  final Duration timeout;

  /// Longest silence allowed on the stream (the server sends a keepalive every 10 s).
  final Duration streamIdleTimeout;

  RecommendationClient({
    required this.baseUrl,
    required this.accessToken,
    http.Client? httpClient,
    this.timeout = const Duration(minutes: 3),
    this.streamIdleTimeout = const Duration(seconds: 45),
  }) : _http = httpClient ?? http.Client();

  /// P4-C: stage events, then one final event with [RecommendationEvent.result].
  /// Emits an [EvidenceException] for HTTP errors, timeouts and a stream that
  /// ends without a result. Cancelling the subscription closes the connection at
  /// once; the backend still finishes and saves the result. Never reconnects.
  Stream<RecommendationEvent> recommendStream(String woundId, {bool regenerate = false}) {
    late final StreamController<RecommendationEvent> out;
    StreamSubscription<String>? lines;
    var closed = false;

    void finish([Object? error]) {
      if (closed) return;
      closed = true;
      if (error != null) out.addError(error);
      out.close();
      lines?.cancel();
    }

    Future<void> start() async {
      try {
        final token = await accessToken();
        if (token == null || token.isEmpty) {
          throw const EvidenceException(EvidenceErrorKind.notSignedIn, 'Not signed in.');
        }
        final sw = Stopwatch()..start();
        final req = http.Request('POST', baseUrl.resolve('/v1/research/recommend/stream'))
          ..headers.addAll({'Authorization': 'Bearer $token', 'Content-Type': 'application/json', 'Accept': 'text/event-stream'})
          ..body = jsonEncode({'wound_id': woundId, if (regenerate) 'regenerate': true});
        final res = await _http.send(req).timeout(timeout);
        if (closed) {
          await res.stream.listen(null).cancel(); // cancelled while connecting: close it now
          return;
        }
        if (res.statusCode != 200) {
          throw _httpError(res.statusCode, await res.stream.toBytes());
        }
        String? event;
        final data = StringBuffer();
        lines = res.stream.transform(utf8.decoder).transform(const LineSplitter()).timeout(streamIdleTimeout).listen(
          (line) {
            if (closed) return;
            try {
              if (line.isEmpty) {
                if (data.isEmpty) return;
                final decoded = jsonDecode(data.toString());
                data.clear();
                final name = event ?? 'message';
                event = null;
                if (decoded is! Map<String, dynamic>) return;
                if (name == 'error') {
                  throw EvidenceException(EvidenceErrorKind.badResponse, '${decoded['message'] ?? 'The recommendation failed.'}');
                }
                final result = decoded['result'];
                if (result is Map<String, dynamic>) {
                  sw.stop();
                  out.add(RecommendationEvent(name, decoded, RecommendationResult.fromJson(result, sw.elapsed)));
                  finish();
                } else {
                  out.add(RecommendationEvent(name, decoded));
                }
              } else if (line.startsWith('event:')) {
                event = line.substring(6).trim();
              } else if (line.startsWith('data:')) {
                if (data.isNotEmpty) data.write('\n');
                data.write(line.substring(5).trimLeft());
              } // ':' lines are comments and keepalives
            } catch (e) {
              finish(_streamError(e));
            }
          },
          onError: (Object e) => finish(_streamError(e)),
          onDone: () => finish(const EvidenceException(
              EvidenceErrorKind.connection, 'The connection closed before the recommendation finished.')),
          cancelOnError: true,
        );
      } catch (e) {
        finish(_streamError(e));
      }
    }

    out = StreamController<RecommendationEvent>(
      onListen: start,
      onCancel: () {
        closed = true;
        return lines?.cancel();
      },
    );
    return out.stream;
  }

  static EvidenceException _streamError(Object e) => switch (e) {
        EvidenceException() => e,
        TimeoutException() =>
          const EvidenceException(EvidenceErrorKind.timeout, 'The recommendation service stopped responding.'),
        SocketException(:final message) =>
          EvidenceException(EvidenceErrorKind.connection, 'Could not reach the recommendation service: $message'),
        http.ClientException(:final message) =>
          EvidenceException(EvidenceErrorKind.connection, 'Could not reach the recommendation service: $message'),
        FormatException() => const EvidenceException(EvidenceErrorKind.badResponse, 'Unreadable progress event.'),
        _ => EvidenceException(EvidenceErrorKind.badResponse, 'Recommendation stream failed (${e.runtimeType}).'),
      };

  static EvidenceException _httpError(int status, List<int> bytes) {
    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}
    final code = (body?['error'] as Map?)?['code'] as String?;
    final message = ((body?['error'] as Map?)?['message'] as String?) ?? 'HTTP $status';
    final kind = switch (status) {
      401 || 403 => EvidenceErrorKind.unauthorized,
      404 => EvidenceErrorKind.notFound,
      422 => EvidenceErrorKind.incomplete,
      503 => EvidenceErrorKind.notReady,
      _ => EvidenceErrorKind.badResponse,
    };
    return EvidenceException(kind, message, statusCode: status, code: code);
  }

  Future<RecommendationResult> recommend(String woundId) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const EvidenceException(EvidenceErrorKind.notSignedIn, 'Not signed in.');
    }
    final sw = Stopwatch()..start();
    final http.Response res;
    try {
      res = await _http
          .post(baseUrl.resolve('/v1/research/recommend'),
              headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
              body: jsonEncode({'wound_id': woundId}))
          .timeout(timeout);
    } on TimeoutException {
      throw const EvidenceException(EvidenceErrorKind.timeout, 'The recommendation service did not answer in time.');
    } on SocketException catch (e) {
      throw EvidenceException(EvidenceErrorKind.connection, 'Could not reach the recommendation service: ${e.message}');
    } on http.ClientException catch (e) {
      throw EvidenceException(EvidenceErrorKind.connection, 'Could not reach the recommendation service: ${e.message}');
    }
    sw.stop();
    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}
    if (res.statusCode == 200 && body != null) return RecommendationResult.fromJson(body, sw.elapsed);
    final code = (body?['error'] as Map?)?['code'] as String?;
    final message = ((body?['error'] as Map?)?['message'] as String?) ?? 'HTTP ${res.statusCode}';
    final kind = switch (res.statusCode) {
      401 || 403 => EvidenceErrorKind.unauthorized,
      404 => EvidenceErrorKind.notFound,
      422 => EvidenceErrorKind.incomplete,
      503 => EvidenceErrorKind.notReady,
      _ => EvidenceErrorKind.badResponse,
    };
    throw EvidenceException(kind, message, statusCode: res.statusCode, code: code);
  }
}
