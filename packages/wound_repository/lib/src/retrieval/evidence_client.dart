// Client for the VerdaSense research retrieval API (verdasense.retrieval.v1).
//
//   POST /v1/research/retrieve  {"wound_id": "<uuid>"}  -> evidence citations
//
// The server reads the saved, user-confirmed T.I.M.E. assessment itself (with
// the caller's token, own rows only), so the app sends only the check id and
// never clinical values. Research-stage supporting evidence, not a
// recommendation. One attempt per call; the token is never logged.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../cv/cv_client.dart' show AccessTokenProvider;

enum EvidenceErrorKind {
  notSignedIn,
  unauthorized,

  /// No saved assessment for this check (or not yours).
  notFound,

  /// The saved assessment can't be used as is.
  incomplete,

  /// Starting up, or the evidence library isn't on the server yet.
  notReady,
  connection,
  timeout,
  badResponse,
}

class EvidenceException implements Exception {
  final EvidenceErrorKind kind;
  final String message;
  final int? statusCode;
  final String? code;
  const EvidenceException(this.kind, this.message, {this.statusCode, this.code});
  @override
  String toString() => 'EvidenceException(${kind.name}${code == null ? '' : ', $code'}): $message';
}

/// One delivered source passage, as a citation.
class EvidenceCitation {
  final int position;
  final String parentId, sourceId, sourceTitle, section;
  final Object? location;
  final int? rerankRank;

  /// Only present when the server is configured to return excerpts.
  final String? excerpt;

  const EvidenceCitation({
    required this.position,
    required this.parentId,
    required this.sourceId,
    required this.sourceTitle,
    required this.section,
    this.location,
    this.rerankRank,
    this.excerpt,
  });

  /// "page 12" / "p. 3-4" style text from the stored location, or null.
  String? get locationText {
    final l = location;
    if (l == null) return null;
    if (l is String) return l.isEmpty ? null : l;
    if (l is Map) {
      final parts = [for (final e in l.entries) if (e.value != null && '${e.value}'.isNotEmpty) '${e.key} ${e.value}'];
      return parts.isEmpty ? null : parts.join(', ').replaceAll('_', ' ');
    }
    return '$l';
  }
}

class EvidenceResult {
  final String requestId;

  /// `complete` or `insufficient_evidence`.
  final String status;
  final String evidenceMode;
  final List<EvidenceCitation> citations;
  final List<String> limitations;
  final Map<String, Object?> valuesUsed;
  final Map<String, double> timingsMs;
  final String? kbReleaseId, configId, embeddingModel, rerankerModel;
  final List<String> deliveredParentIds, selectedParentIds;
  final int? contextTokens;
  final Duration roundTrip;

  const EvidenceResult({
    required this.requestId,
    required this.status,
    required this.evidenceMode,
    required this.citations,
    required this.limitations,
    required this.valuesUsed,
    required this.timingsMs,
    required this.roundTrip,
    this.kbReleaseId,
    this.configId,
    this.embeddingModel,
    this.rerankerModel,
    this.deliveredParentIds = const [],
    this.selectedParentIds = const [],
    this.contextTokens,
  });

  bool get hasEvidence => status == 'complete' && citations.isNotEmpty;

  factory EvidenceResult.fromJson(Map<String, dynamic> j, Duration roundTrip) {
    if (j['contract_version'] != 'verdasense.retrieval.v1') {
      throw const EvidenceException(EvidenceErrorKind.badResponse, 'Not a verdasense.retrieval.v1 response.');
    }
    final r = (j['retrieval'] as Map?)?.cast<String, dynamic>() ?? const {};
    List<String> ids(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];
    return EvidenceResult(
      requestId: '${j['request_id']}',
      status: '${j['status']}',
      evidenceMode: '${j['evidence_mode'] ?? 'citations_only'}',
      citations: [
        for (final e in (j['evidence'] as List? ?? const []))
          if (e is Map)
            EvidenceCitation(
              position: (e['position'] as num?)?.toInt() ?? 0,
              parentId: '${e['parent_id']}',
              sourceId: '${e['source_id'] ?? ''}',
              sourceTitle: '${e['source_title'] ?? ''}',
              section: '${e['section'] ?? ''}',
              location: e['location'],
              rerankRank: (e['rerank_rank'] as num?)?.toInt(),
              excerpt: e['excerpt'] as String?,
            ),
      ],
      limitations: [for (final x in (j['limitations'] as List? ?? const [])) '$x'],
      valuesUsed: ((j['assessment'] as Map?)?['values_used'] as Map?)?.cast<String, Object?>() ?? const {},
      timingsMs: {
        for (final e in ((j['timings_ms'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
      },
      roundTrip: roundTrip,
      kbReleaseId: r['kb_release_id'] as String?,
      configId: r['config_id'] as String?,
      embeddingModel: r['embedding_model'] as String?,
      rerankerModel: r['reranker_model'] as String?,
      deliveredParentIds: ids(r['delivered_parent_ids']),
      selectedParentIds: ids(r['selected_parent_ids']),
      contextTokens: (r['context_tokens'] as num?)?.toInt(),
    );
  }
}

class EvidenceClient {
  final Uri baseUrl;
  final AccessTokenProvider accessToken;
  final http.Client _http;
  final Duration timeout;

  EvidenceClient({
    required this.baseUrl,
    required this.accessToken,
    http.Client? httpClient,
    this.timeout = const Duration(minutes: 3),
  }) : _http = httpClient ?? http.Client();

  Future<EvidenceResult> retrieve(String woundId) async {
    final token = await accessToken();
    if (token == null || token.isEmpty) {
      throw const EvidenceException(EvidenceErrorKind.notSignedIn, 'Not signed in.');
    }
    final sw = Stopwatch()..start();
    final http.Response res;
    try {
      res = await _http
          .post(baseUrl.resolve('/v1/research/retrieve'),
              headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
              body: jsonEncode({'wound_id': woundId}))
          .timeout(timeout);
    } on TimeoutException {
      throw const EvidenceException(EvidenceErrorKind.timeout, 'The evidence service did not answer in time.');
    } on SocketException catch (e) {
      throw EvidenceException(EvidenceErrorKind.connection, 'Could not reach the evidence service: ${e.message}');
    } on http.ClientException catch (e) {
      throw EvidenceException(EvidenceErrorKind.connection, 'Could not reach the evidence service: ${e.message}');
    }
    sw.stop();
    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {}
    if (res.statusCode == 200 && body != null) return EvidenceResult.fromJson(body, sw.elapsed);
    final code = (body?['error'] as Map?)?['code'] as String?;
    final message = ((body?['error'] as Map?)?['message'] as String?) ?? 'HTTP ${res.statusCode}';
    final kind = switch (res.statusCode) {
      401 || 403 => EvidenceErrorKind.unauthorized,
      404 => EvidenceErrorKind.notFound,
      422 when code == 'assessment_incomplete' => EvidenceErrorKind.incomplete,
      503 => EvidenceErrorKind.notReady,
      _ => EvidenceErrorKind.badResponse,
    };
    throw EvidenceException(kind, message, statusCode: res.statusCode, code: code);
  }
}
