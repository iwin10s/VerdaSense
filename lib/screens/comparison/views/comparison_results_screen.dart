import 'dart:async';
import 'dart:developer';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http/http.dart' as http;
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/widgets/comparison_change.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:wound_repository/wound_repository.dart';

/// The result of comparing two checks (component_inventory.md §6, decision
/// AO): both photos with their own areas, the same-method change, the tissue
/// maps and bars, and the outline overlay.
///
/// The overlay is always drawn here from the two masks (so past comparisons
/// use the current colours); the stored overlay picture isn't shown.
class ComparisonResultsScreen extends StatefulWidget {
  const ComparisonResultsScreen({super.key});

  static const String overlayCaption = 'The photos may be framed differently, so this is a rough guide.';
  static const String footerCaption = 'Measured change only. Ask your clinic about healing.';

  @override
  State<ComparisonResultsScreen> createState() => _ComparisonResultsScreenState();
}

class _ComparisonResultsScreenState extends State<ComparisonResultsScreen> {
  Uint8List? _overlayPng;
  bool _isLoadingOverlay = false;
  bool _overlayFailed = false;
  String? _currentMaskAUrl;
  String? _currentMaskBUrl;

  Future<void> _loadOverlayImage(String? maskAUrl, String? maskBUrl) async {
    if (maskAUrl == null || maskBUrl == null || _isLoadingOverlay) return;
    setState(() {
      _isLoadingOverlay = true;
      _overlayFailed = false;
      _currentMaskAUrl = maskAUrl;
      _currentMaskBUrl = maskBUrl;
    });
    try {
      final overlay = await _createOverlayImage(maskAUrl, maskBUrl);
      final png = await overlay.toByteData(format: ui.ImageByteFormat.png);
      if (mounted) {
        setState(() {
          _overlayPng = png?.buffer.asUint8List();
          _isLoadingOverlay = false;
        });
      }
    } catch (e) {
      log('Error drawing overlay: $e');
      if (mounted) {
        setState(() {
          _isLoadingOverlay = false;
          _overlayFailed = true;
        });
      }
    }
  }

  Future<ui.Image> _createOverlayImage(String maskAUrl, String maskBUrl) async {
    if (maskAUrl.isEmpty || maskBUrl.isEmpty) throw Exception('Missing masks');
    final responses = await Future.wait([http.get(Uri.parse(maskAUrl)), http.get(Uri.parse(maskBUrl))]);
    if (responses[0].statusCode != 200 || responses[1].statusCode != 200) {
      throw Exception('Mask download failed (${responses[0].statusCode}, ${responses[1].statusCode})');
    }
    if (responses[0].body.startsWith('<!DOCTYPE') || responses[1].body.startsWith('<!DOCTYPE')) {
      throw Exception('Stored mask is not an image');
    }

    const int kDisplayWidth = 600;
    final codecA = await ui.instantiateImageCodec(responses[0].bodyBytes, targetWidth: kDisplayWidth);
    final codecB = await ui.instantiateImageCodec(responses[1].bodyBytes, targetWidth: kDisplayWidth);
    var imageA = (await codecA.getNextFrame()).image;
    final imageB = (await codecB.getNextFrame()).image;
    if (imageA.height != imageB.height) {
      imageA = await _resizeImage(imageA, imageB.width, imageB.height);
    }
    final width = imageA.width;
    final height = imageA.height;
    final bytesA = await imageA.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytesB = await imageB.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (bytesA == null || bytesB == null) throw Exception('Error reading bytes');

    final isolateResult = await compute(processComparisonTask, OverlayTaskData(bytesA, bytesB, width, height));
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(isolateResult.rawOverlayBytes, width, height, ui.PixelFormat.rgba8888, completer.complete);
    return completer.future;
  }

  Future<ui.Image> _resizeImage(ui.Image image, int width, int height) async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint(),
    );
    return recorder.endRecording().toImage(width, height);
  }

  void _maybeLoadOverlay(ComparisonState state) {
    if (state.previousWoundMaskUrl == null || state.currentWoundMaskUrl == null) return;
    if (_overlayPng == null ||
        _currentMaskAUrl != state.previousWoundMaskUrl ||
        _currentMaskBUrl != state.currentWoundMaskUrl) {
      _loadOverlayImage(state.previousWoundMaskUrl, state.currentWoundMaskUrl);
    }
  }

  @override
  void initState() {
    super.initState();
    // A past comparison may already be loaded when this opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeLoadOverlay(context.read<ComparisonBloc>().state);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ComparisonBloc, ComparisonState>(
      listener: (context, state) => _maybeLoadOverlay(state),
      child: BlocBuilder<ComparisonBloc, ComparisonState>(
        builder: (context, state) {
          final earlier = state.previousWound;
          final later = state.currentWound;

          Widget page(String title, Widget body, {String? subtitle}) => Scaffold(
                appBar: AppTopBar.detail(title: title, subtitle: subtitle),
                body: body,
              );

          if (state.status == ComparisonStatus.loading) {
            return page(
              'Comparison',
              const StateView(kind: StateViewKind.loading, title: 'Comparing the two checks…', layout: StateViewLayout.fullPage),
            );
          }
          if (state.status == ComparisonStatus.failure || earlier == null || later == null) {
            return page(
              'Comparison',
              StateView(
                kind: StateViewKind.error,
                layout: StateViewLayout.fullPage,
                title: "Couldn't compare these checks",
                message: 'Check your connection, then go back and try again.',
                actionLabel: 'Go back',
                onAction: () => Navigator.of(context).maybePop(),
              ),
            );
          }

          return page(
            comparisonTitle(earlier.createdAt, later.createdAt),
            subtitle: woundSiteLabel(woundSiteOf(later)),
            ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageMargin,
                AppSpacing.md,
                AppSpacing.pageMargin,
                AppSpacing.xl,
              ),
              children: [
                _PhotosCard(earlier: earlier, later: later, state: state),
                const SizedBox(height: AppSpacing.md),
                _ChangeCard(earlier: earlier, later: later),
                if (_hasTissue(earlier, later)) ...[
                  const SizedBox(height: AppSpacing.md),
                  _TissueCard(earlier: earlier, later: later),
                ],
                const SizedBox(height: AppSpacing.md),
                _OverlayCard(
                  available: (state.previousWoundMaskUrl?.isNotEmpty ?? false) &&
                      (state.currentWoundMaskUrl?.isNotEmpty ?? false),
                  png: _overlayPng,
                  loading: _isLoadingOverlay,
                  failed: _overlayFailed,
                  heroTag: woundImageHeroTag('${earlier.originalImageName}+${later.originalImageName}', WoundImageView.overlay),
                  onRetry: () => _loadOverlayImage(state.previousWoundMaskUrl, state.currentWoundMaskUrl),
                ),
                const SizedBox(height: AppSpacing.md),
                const InfoBanner(message: ComparisonResultsScreen.footerCaption, layout: InfoBannerLayout.caption),
              ],
            ),
          );
        },
      ),
    );
  }

  static bool _hasTissue(WoundImageModel a, WoundImageModel b) =>
      a.tissueComposition != null ||
      b.tissueComposition != null ||
      (a.tissueUrl?.isNotEmpty ?? false) ||
      (b.tissueUrl?.isNotEmpty ?? false);
}

String _shortDate(WoundImageModel check) =>
    check.createdAt == null ? '' : formatDayMonth(check.createdAt!);

String _areaText(WoundImageModel check) {
  final area = checkArea(check);
  return formatArea(area.value, calibrated: area.calibrated, approximate: area.approximate);
}

void _openViewer(BuildContext context, {required String? url, String? cacheKey, ImageProvider? image, required String heroTag, required String title}) {
  if (url == null && image == null) return;
  Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => FullScreenImageViewer(imageUrl: url, cacheKey: cacheKey, image: image, heroTag: heroTag, title: title),
  ));
}

/// Both photos (outline if there is one), each with its date and own area.
class _PhotosCard extends StatelessWidget {
  const _PhotosCard({required this.earlier, required this.later, required this.state});

  final WoundImageModel earlier;
  final WoundImageModel later;
  final ComparisonState state;

  Widget _side(BuildContext context, String letter, WoundImageModel check, String? overlay) {
    final hasOverlay = overlay != null && overlay.isNotEmpty;
    final view = hasOverlay ? WoundImageView.outline : WoundImageView.photo;
    final url = hasOverlay ? overlay : check.imageUrl;
    final key = hasOverlay ? woundOverlayCacheKey(check) : woundImageCacheKey(check);
    final tag = woundImageHeroTag(check.originalImageName, view);
    final date = check.createdAt == null ? '' : formatDate(check.createdAt!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WoundImageFrame(
          imageUrl: url,
          cacheKey: key,
          aspectRatio: 1,
          cornerLabel: '$letter · ${_shortDate(check)}',
          semanticLabel: '$letter, ${hasOverlay ? 'outline' : 'photo'}, $date',
          heroTag: tag,
          onTap: () => _openViewer(context, url: url, cacheKey: key, heroTag: tag, title: '$letter, $date'),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(date, style: AppTypography.bodyMd.copyWith(color: AppColors.textHeading, fontWeight: FontWeight.w600)),
        Text(_areaText(check), style: AppTypography.bodySm.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _side(context, 'A', earlier, state.previousWoundOverlayUrl)),
          const SizedBox(width: AppSpacing.smd),
          Expanded(child: _side(context, 'B', later, state.currentWoundOverlayUrl)),
        ],
      ),
    );
  }
}

/// Earlier → later area and the same-method change, or why it isn't shown.
class _ChangeCard extends StatelessWidget {
  const _ChangeCard({required this.earlier, required this.later});

  final WoundImageModel earlier;
  final WoundImageModel later;

  @override
  Widget build(BuildContext context) {
    final change = comparisonChange(earlier, later);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('WOUND AREA', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${_areaText(earlier)} → ${_areaText(later)}',
            semanticsLabel: '${spokenArea(_areaText(earlier))} to ${spokenArea(_areaText(later))}',
            style: AppTypography.titleMd.copyWith(color: AppColors.textHeading),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (change == null)
            const InfoBanner(message: kMeasuredDifferentlyText, tone: InfoBannerTone.neutral)
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                AreaDeltaChip(
                  delta: change.delta,
                  unit: change.calibrated ? DeltaUnit.cm2 : DeltaUnit.px2,
                  approximate: change.approximate,
                ),
                AreaDeltaChip(delta: change.percent, unit: DeltaUnit.percent, approximate: change.approximate),
              ],
            ),
        ],
      ),
    );
  }
}

/// Both tissue maps, the map key, and each check's tissue bar.
class _TissueCard extends StatelessWidget {
  const _TissueCard({required this.earlier, required this.later});

  final WoundImageModel earlier;
  final WoundImageModel later;

  Widget _map(BuildContext context, String letter, WoundImageModel check) {
    final tag = woundImageHeroTag(check.originalImageName, WoundImageView.tissueMap);
    final date = check.createdAt == null ? '' : formatDate(check.createdAt!);
    return WoundImageFrame(
      imageUrl: check.tissueUrl,
      cacheKey: woundTissueMapCacheKey(check),
      cornerLabel: '$letter · ${_shortDate(check)}',
      semanticLabel: '$letter, tissue map, $date',
      heroTag: tag,
      onTap: () => _openViewer(context,
          url: check.tissueUrl, cacheKey: woundTissueMapCacheKey(check), heroTag: tag, title: 'Tissue map $letter, $date'),
    );
  }

  Widget _bar(String letter, WoundImageModel check) {
    final c = check.tissueComposition;
    return TissueCompositionBar(
      variant: TissueBarVariant.compact,
      dateLabel: '$letter · ${_shortDate(check)}',
      granulationPercent: c?.granulationPercent ?? 0,
      sloughPercent: c?.sloughPercent ?? 0,
      necroticPercent: c?.necroticPercent ?? 0,
      state: c == null ? TissueDataState.notAvailable : TissueDataState.normal,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('TISSUE', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _map(context, 'A', earlier)),
              const SizedBox(width: AppSpacing.smd),
              Expanded(child: _map(context, 'B', later)),
            ],
          ),
          const SizedBox(height: AppSpacing.smd),
          const TissueLegend(showPercentages: false),
          const SizedBox(height: AppSpacing.md),
          _bar('A', earlier),
          const SizedBox(height: AppSpacing.smd),
          _bar('B', later),
        ],
      ),
    );
  }
}

/// The outline overlay with its three-case legend and the rough-guide note.
class _OverlayCard extends StatelessWidget {
  const _OverlayCard({
    required this.available,
    required this.png,
    required this.loading,
    required this.failed,
    required this.heroTag,
    required this.onRetry,
  });

  /// Both checks have a stored mask (else the overlay can't be drawn).
  final bool available;
  final Uint8List? png;
  final bool loading;
  final bool failed;
  final String heroTag;
  final VoidCallback onRetry;

  static const String earlierLabel = 'Earlier check only';
  static const String laterLabel = 'Later check only (dotted)';
  static const String bothLabel = 'Both (striped)';
  static const String notAvailableText = "The outline overlay isn't available for these checks.";

  @override
  Widget build(BuildContext context) {
    final Widget image;
    if (!available) {
      image = const StateView(kind: StateViewKind.empty, title: notAvailableText, icon: Icons.layers_clear_outlined);
    } else if (loading) {
      image = const StateView(kind: StateViewKind.loading, title: 'Drawing the overlay…');
    } else if (failed || png == null) {
      image = StateView(
        kind: StateViewKind.error,
        title: "The overlay couldn't be drawn",
        actionLabel: 'Try again',
        onAction: onRetry,
      );
    } else {
      final provider = MemoryImage(png!);
      image = WoundImageFrame(
        image: provider,
        aspectRatio: 1,
        semanticLabel: 'Outline overlay of the two checks',
        heroTag: heroTag,
        onTap: () => _openViewer(context, url: null, image: provider, heroTag: heroTag, title: 'Outline overlay'),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('OUTLINE OVERLAY', style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          image,
          const SizedBox(height: AppSpacing.smd),
          const LegendItem(color: AppColors.compareEarlier, label: earlierLabel, shape: SwatchShape.square),
          const SizedBox(height: AppSpacing.sm),
          const LegendItem(color: AppColors.compareLater, label: laterLabel, shape: SwatchShape.square),
          const SizedBox(height: AppSpacing.sm),
          const LegendItem(color: AppColors.compareBoth, label: bothLabel, shape: SwatchShape.square),
          const SizedBox(height: AppSpacing.smd),
          const InfoBanner(message: ComparisonResultsScreen.overlayCaption, layout: InfoBannerLayout.caption),
        ],
      ),
    );
  }
}
