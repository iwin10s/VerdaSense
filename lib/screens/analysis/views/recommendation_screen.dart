import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/views/evidence_screen.dart' show EvidenceScreen;
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';

/// Dressing recommendation for one saved check (P4-A, P4-C). Displays exactly
/// what the backend returned; no rules, prompts or dressing logic live in the app.
///
/// P4-C: while the backend works, the screen lists the real stages it reports
/// (server-sent events). A saved recommendation is shown directly with its
/// date. One request per opening; "Try again" after an error is a new request
/// (the backend never starts a second paid generation for it); "Regenerate"
/// is the only action that asks for a new generation, after a confirmation.
class RecommendationScreen extends StatefulWidget {
  const RecommendationScreen({super.key, required this.woundId});

  final String woundId;

  static const String title = 'Dressing recommendation';
  static const String disclaimer =
      'Research prototype. Not a clinically validated recommendation and not a substitute for a clinician.';
  static const String loadingTitle = 'Preparing the recommendation…';
  static const String loadingMessage = 'This can take up to a minute.';
  static const String notGeneratedTitle = 'No recommendation generated yet';
  static const String testTitle = 'Test output, not a recommendation';
  static const String blockedTitle = 'Suggestion withheld';
  static const String insufficientTitle = 'Not enough information';
  static const String unavailableTitle = 'The recommendation service is unavailable';
  static const String savedLabel = 'Saved recommendation';
  static const String regenerateLabel = 'Regenerate';
  static const String regenerateTitle = 'Generate a new recommendation?';
  static const String regenerateMessage =
      'This runs the AI again on the same saved assessment and evidence and may incur an API charge. '
      'The current saved recommendation is kept.';
  static const Key categoriesKey = ValueKey('rec-categories');
  static const Key explanationKey = ValueKey('rec-explanation');
  static const Key statusKey = ValueKey('rec-status');
  static const Key progressKey = ValueKey('rec-progress');
  static const Key savedKey = ValueKey('rec-saved');
  static const Key regenerateKey = ValueKey('rec-regenerate');

  /// Plain-language text of each backend stage; unknown stages are not shown.
  static String? stageText(RecommendationEvent e) => switch (e.stage) {
        'assessment_loaded' => 'Assessment loaded',
        'rules_completed' => 'Rule checks completed',
        'retrieval_started' => 'Retrieving clinical evidence…',
        'evidence_ready' => 'Clinical evidence ${e.cached ? 'loaded' : 'retrieved'}'
            '${e.sourceCount == null ? '' : ' — ${e.sourceCount} sources'}',
        'cached_result' => 'Saved recommendation found',
        'waiting_for_generation' => 'Waiting for a recommendation already in progress…',
        'generation_started' => 'Generating dressing recommendation…',
        'validation_started' => 'Validating recommendation…',
        _ => null,
      };

  static Future<void> open(BuildContext context, String woundId) {
    final client = context.read<RecommendationClient>();
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) =>
          RepositoryProvider<RecommendationClient>.value(value: client, child: RecommendationScreen(woundId: woundId)),
    ));
  }

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  StreamSubscription<RecommendationEvent>? _sub;
  final List<String> _stages = [];
  RecommendationResult? _result;
  Object? _error;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _sub?.cancel(); // closes the connection; the backend still finishes and saves
    super.dispose();
  }

  void _start({bool regenerate = false}) {
    _sub?.cancel();
    setState(() {
      _stages.clear();
      _error = null;
      _running = true;
      if (!regenerate) _result = null;
    });
    _sub = context.read<RecommendationClient>().recommendStream(widget.woundId, regenerate: regenerate).listen(
      (e) {
        if (!mounted) return;
        setState(() {
          if (e.result != null) {
            _result = e.result;
            _running = false;
          } else {
            final t = RecommendationScreen.stageText(e);
            if (t != null) _stages.add(t);
          }
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _error = e;
          _running = false;
        });
      },
      onDone: () {
        if (mounted && _running) setState(() => _running = false);
      },
      cancelOnError: true,
    );
  }

  Future<void> _confirmRegenerate() async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        title: RecommendationScreen.regenerateTitle,
        message: RecommendationScreen.regenerateMessage,
        primaryAction: AppButton(label: RecommendationScreen.regenerateLabel, onPressed: () => Navigator.of(ctx).pop(true)),
        secondaryAction: AppButton(
            label: 'Cancel', variant: AppButtonVariant.secondary, onPressed: () => Navigator.of(ctx).pop(false)),
      ),
    );
    if (ok == true && mounted) _start(regenerate: true);
  }

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      const InfoBanner(message: RecommendationScreen.disclaimer),
      const SizedBox(height: AppSpacing.md),
    ];
    if (_running) {
      children.add(_progress());
      children.add(const SizedBox(height: AppSpacing.md));
    }
    if (_error != null) {
      final e = _error;
      final copy = EvidenceScreen.failureCopy(e is EvidenceException ? e.kind : EvidenceErrorKind.badResponse);
      children.add(AppCard(
          child: StateView(
              kind: StateViewKind.error, title: copy.title, message: copy.message, actionLabel: 'Try again', onAction: _start)));
      children.add(const SizedBox(height: AppSpacing.md));
    }
    if (_result != null) children.addAll(_resultView(_result!));
    return Scaffold(
      appBar: const AppTopBar.detail(title: RecommendationScreen.title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.pageMargin, AppSpacing.md, AppSpacing.pageMargin, AppSpacing.xl),
        children: children,
      ),
    );
  }

  Widget _progress() {
    final body = AppTypography.bodyMd.copyWith(color: AppColors.textHeading);
    if (_stages.isEmpty) {
      return const AppCard(
          key: RecommendationScreen.progressKey,
          child: StateView(
              kind: StateViewKind.loading,
              title: RecommendationScreen.loadingTitle,
              message: RecommendationScreen.loadingMessage));
    }
    return AppCard(
      key: RecommendationScreen.progressKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(RecommendationScreen.loadingTitle, style: AppTypography.labelMd.copyWith(color: AppColors.textHeading)),
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < _stages.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(children: [
              SizedBox(
                width: 20,
                height: 20,
                child: i == _stages.length - 1
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : const Icon(Icons.check_circle, size: 20, color: AppColors.success),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(_stages[i], style: body)),
            ]),
          ),
      ]),
    );
  }

  List<Widget> _resultView(RecommendationResult r) {
    final secondary = AppTypography.bodySm.copyWith(color: AppColors.textSecondary);
    final heading = AppTypography.labelMd.copyWith(color: AppColors.textHeading);
    final body = AppTypography.bodyMd.copyWith(color: AppColors.textHeading);
    final statusTitle = switch (r.status) {
      RecommendationStatus.complete => null,
      RecommendationStatus.deterministicOnly => RecommendationScreen.notGeneratedTitle,
      RecommendationStatus.mockTest => RecommendationScreen.testTitle,
      RecommendationStatus.safetyBlocked => RecommendationScreen.blockedTitle,
      RecommendationStatus.insufficientInput => RecommendationScreen.insufficientTitle,
      RecommendationStatus.unavailable || RecommendationStatus.unknown => RecommendationScreen.unavailableTitle,
    };
    final explanationLabel = switch (r.explanationSource) {
      'llm' => 'AI-generated explanation (research)',
      'deterministic' => 'Rule check (not AI-generated)',
      'mock' => 'Test text (not AI-generated)',
      _ => null,
    };
    final out = <Widget>[];
    final cache = r.cache;
    if (r.status == RecommendationStatus.complete && cache != null && cache.isSaved) {
      final at = cache.savedAt;
      out.add(Padding(
        key: RecommendationScreen.savedKey,
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Row(children: [
          const Icon(Icons.bookmark_outline, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
              child: Text(
                  '${RecommendationScreen.savedLabel}${at == null ? '' : ' · ${formatDate(at)} ${formatTime(at)}'}',
                  style: secondary)),
        ]),
      ));
    }
    if (statusTitle != null) {
      out.add(AppCard(
        key: RecommendationScreen.statusKey,
        child: StateView(
            kind: r.status == RecommendationStatus.unavailable ? StateViewKind.error : StateViewKind.empty,
            title: statusTitle,
            message: r.limitations.length > 1 ? r.limitations[1] : null),
      ));
      out.add(const SizedBox(height: AppSpacing.md));
    }
    final card = <Widget>[];
    if (r.categories.isNotEmpty) {
      card.addAll([
        Text(r.status == RecommendationStatus.mockTest ? 'Dressing types (TEST)' : 'Dressing types to discuss', style: heading),
        const SizedBox(height: AppSpacing.xs),
        Column(
          key: RecommendationScreen.categoriesKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final c in r.categories)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text('• ${c.name}${c.citationRefs.isEmpty ? '' : '  [${c.citationRefs.join(', ')}]'}', style: body),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
      ]);
    }
    if (r.explanation != null && explanationLabel != null) {
      card.addAll([
        Text(explanationLabel, style: heading),
        const SizedBox(height: AppSpacing.xs),
        Text(r.explanation!, key: RecommendationScreen.explanationKey, style: body),
        const SizedBox(height: AppSpacing.sm),
      ]);
    }
    if (r.cautions.isNotEmpty) {
      card.addAll([
        Text('Cautions', style: heading),
        const SizedBox(height: AppSpacing.xs),
        for (final c in r.cautions)
          Padding(padding: const EdgeInsets.only(bottom: AppSpacing.xs), child: Text('• $c', style: body)),
      ]);
    }
    if (r.referralMessage != null) {
      card.addAll([const SizedBox(height: AppSpacing.xs), Text(r.referralMessage!, style: body)]);
    }
    if (card.isNotEmpty) {
      out.add(AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: card)));
    }
    // Regenerate: shown when the backend reports cache support; enabled only when it says a new generation is allowed.
    if (cache != null && r.status != RecommendationStatus.insufficientInput && r.status != RecommendationStatus.mockTest) {
      out.add(const SizedBox(height: AppSpacing.md));
      out.add(AppButton(
        key: RecommendationScreen.regenerateKey,
        label: RecommendationScreen.regenerateLabel,
        variant: AppButtonVariant.secondary,
        onPressed: cache.regenerateAvailable && !_running ? _confirmRegenerate : null,
      ));
      if (!cache.regenerateAvailable && cache.regenerateReason != null) {
        out.add(Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs), child: Text(cache.regenerateReason!, style: secondary)));
      }
    }
    if (r.sources.isNotEmpty) {
      out.addAll([
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: 'Supporting sources (${r.sources.length})'),
              const SizedBox(height: AppSpacing.sm),
              for (final s in r.sources)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${s.ref}  ${s.title}', style: heading),
                    Text(s.section, style: body),
                    if (s.locationText != null) Text(s.locationText!, style: secondary),
                  ]),
                ),
            ],
          ),
        ),
      ]);
    }
    out.add(const SizedBox(height: AppSpacing.md));
    for (final l in r.limitations.skip(1)) {
      out.add(Padding(padding: const EdgeInsets.only(bottom: AppSpacing.xs), child: Text(l, style: secondary)));
    }
    String s(String k) => r.timingsMs[k] == null ? '–' : '${(r.timingsMs[k]! / 1000).toStringAsFixed(1)} s';
    out.add(Text('Time: ${(r.roundTrip.inMilliseconds / 1000).toStringAsFixed(1)} s (server ${s('total')}, retrieval ${s('retrieval')})',
        style: secondary));
    return out;
  }
}
