import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Research-stage supporting evidence for one saved check (P3-A).
///
/// The server retrieves passages for the saved, user-confirmed T.I.M.E.
/// assessment (a value you changed is used, not the AI's). This screen shows
/// which sources were found; it never shows a recommendation and changes
/// nothing. One request when the screen opens; Try again only after an error.
class EvidenceScreen extends StatefulWidget {
  const EvidenceScreen({super.key, required this.woundId});

  final String woundId;

  static const String title = 'Supporting evidence';
  static const String banner =
      'Research preview. These are guideline passages a research system found for your saved assessment. They are not a treatment recommendation and have not been checked by a clinician.';
  static const String loadingTitle = 'Finding supporting evidence…';
  static const String loadingMessage = 'This can take up to a minute.';
  static const String insufficientTitle = 'Not enough supporting evidence';
  static const String insufficientMessage = 'No reliable passage was found for this assessment.';
  static const String researchLabel = 'Research details';
  static Key citationKey(int position) => ValueKey('evidence-citation-$position');

  static Future<void> open(BuildContext context, String woundId) {
    final client = context.read<EvidenceClient>();
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => RepositoryProvider<EvidenceClient>.value(value: client, child: EvidenceScreen(woundId: woundId)),
    ));
  }

  static ({String title, String message}) failureCopy(EvidenceErrorKind kind) => switch (kind) {
        EvidenceErrorKind.notSignedIn ||
        EvidenceErrorKind.unauthorized =>
          (title: 'Please sign in again', message: 'Your session has ended. Sign in again, then retry.'),
        EvidenceErrorKind.notFound =>
          (title: 'No saved assessment', message: 'This check has no saved T.I.M.E. assessment to find evidence for.'),
        EvidenceErrorKind.incomplete =>
          (title: "This assessment can't be used", message: 'Some saved values are missing or out of range.'),
        EvidenceErrorKind.notReady =>
          (title: "The evidence service isn't ready", message: 'It may be starting up or not set up yet. Try again in a minute.'),
        EvidenceErrorKind.connection =>
          (title: "We couldn't reach the evidence service", message: 'Check your connection and try again.'),
        EvidenceErrorKind.timeout => (title: 'This is taking too long', message: 'The service may be starting up. Try again.'),
        EvidenceErrorKind.badResponse => (title: 'Something went wrong', message: 'Try again.'),
      };

  @override
  State<EvidenceScreen> createState() => _EvidenceScreenState();
}

class _EvidenceScreenState extends State<EvidenceScreen> {
  late Future<EvidenceResult> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<EvidenceResult> _load() => context.read<EvidenceClient>().retrieve(widget.woundId);

  void _retry() => setState(() {
        _future = _load();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppTopBar.detail(title: EvidenceScreen.title),
      body: FutureBuilder<EvidenceResult>(
        future: _future,
        builder: (context, snap) {
          final children = <Widget>[
            const InfoBanner(message: EvidenceScreen.banner),
            const SizedBox(height: AppSpacing.md),
          ];
          if (snap.connectionState != ConnectionState.done) {
            children.add(const AppCard(
              child: StateView(
                  kind: StateViewKind.loading, title: EvidenceScreen.loadingTitle, message: EvidenceScreen.loadingMessage),
            ));
          } else if (snap.hasError) {
            final e = snap.error;
            final copy = EvidenceScreen.failureCopy(e is EvidenceException ? e.kind : EvidenceErrorKind.badResponse);
            children.add(AppCard(
              child: StateView(
                kind: StateViewKind.error,
                title: copy.title,
                message: copy.message,
                actionLabel: 'Try again',
                onAction: _retry,
              ),
            ));
          } else {
            children.addAll(_result(snap.data!));
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.pageMargin, AppSpacing.md, AppSpacing.pageMargin, AppSpacing.xl),
            children: children,
          );
        },
      ),
    );
  }

  List<Widget> _result(EvidenceResult r) {
    final secondary = AppTypography.bodySm.copyWith(color: AppColors.textSecondary);
    if (!r.hasEvidence) {
      return [
        const AppCard(
          child: StateView(
              kind: StateViewKind.empty, title: EvidenceScreen.insufficientTitle, message: EvidenceScreen.insufficientMessage),
        ),
        ..._limitations(r, secondary),
        _research(r, secondary),
      ];
    }
    return [
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(title: '${r.citations.length} sources found'),
            const SizedBox(height: AppSpacing.sm),
            for (final c in r.citations)
              Padding(
                key: EvidenceScreen.citationKey(c.position),
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.sourceTitle, style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
                    const SizedBox(height: AppSpacing.xs),
                    Text(c.section, style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading)),
                    if (c.locationText != null) Text(c.locationText!, style: secondary),
                    if (c.excerpt != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(c.excerpt!, style: secondary),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
      ..._limitations(r, secondary),
      _research(r, secondary),
    ];
  }

  List<Widget> _limitations(EvidenceResult r, TextStyle style) => [
        const SizedBox(height: AppSpacing.md),
        for (final l in r.limitations)
          Padding(padding: const EdgeInsets.only(bottom: AppSpacing.xs), child: Text(l, style: style)),
      ];

  Widget _research(EvidenceResult r, TextStyle style) {
    String ms(String k) => r.timingsMs[k] == null ? '–' : '${(r.timingsMs[k]! / 1000).toStringAsFixed(1)} s';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(EvidenceScreen.researchLabel, style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
        children: [
          for (final line in [
            'Total (app round trip): ${(r.roundTrip.inMilliseconds / 1000).toStringAsFixed(1)} s',
            'Server total: ${ms('backend_total_ms')} · retrieval ${ms('retrieval_total_ms')}',
            'Embedding ${ms('embedding_ms')} · search ${ms('vector_search_ms')} · rerank ${ms('rerank_ms')}',
            'Values used: ${r.valuesUsed.entries.where((e) => e.key != 'notes').map((e) => '${e.key}=${e.value}').join(', ')}',
            'Delivered: ${r.deliveredParentIds.join(', ')}',
            'Context: ${r.contextTokens ?? '–'} tokens · ${r.evidenceMode}',
            'KB ${r.kbReleaseId ?? '–'} · ${r.configId ?? '–'}',
            '${r.embeddingModel ?? ''} · ${r.rerankerModel ?? ''}',
            'Request ${r.requestId}',
          ])
            Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(line, style: style))),
        ],
      ),
    );
  }
}
