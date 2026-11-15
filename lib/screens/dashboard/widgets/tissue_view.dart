import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/theme/app_colors.dart';
import 'package:verdasense/theme/app_radii.dart';
import 'package:verdasense/theme/app_spacing.dart';
import 'package:verdasense/theme/app_typography.dart';
import 'package:wound_repository/wound_repository.dart';

/// Progress — Tissue: the existing tissue timeline, hosted with token-level
/// restyle only (decision AN). Replaced in Batch 7 (TissueCompositionBar,
/// TissueLegend).
class TissueView extends StatelessWidget {
  const TissueView({super.key, required this.wounds});

  /// The wound's checks, oldest first.
  final List<WoundImageModel> wounds;

  @override
  Widget build(BuildContext context) {
    final withTissue = wounds.where((w) => w.tissueUrl != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const InfoBanner(
          tone: InfoBannerTone.warning,
          message:
              'Tissue classification shown visually. Quantitative tissue percentages will be available in a future update.',
        ),
        const SizedBox(height: AppSpacing.smd),
        // Wrap (not Row) so the legend can't overflow at large text.
        const Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.xs,
          children: [
            _LegendDot(color: AppColors.tissueGranulation, label: 'Granulation'),
            _LegendDot(color: AppColors.tissueSlough, label: 'Slough'),
            _LegendDot(color: AppColors.tissueNecrotic, label: 'Necrotic'),
          ],
        ),
        const SizedBox(height: AppSpacing.smd),
        if (withTissue.isEmpty)
          const AppCard(
            child: StateView(
              kind: StateViewKind.empty,
              title: 'No tissue images available yet',
              icon: Icons.image_outlined,
            ),
          )
        else
          SizedBox(
            height: 130,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: withTissue.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.smd),
              itemBuilder: (context, index) => _TissueThumbnail(wound: withTissue[index]),
            ),
          ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: AppTypography.labelSm.copyWith(color: AppColors.textBody)),
      ],
    );
  }
}

class _TissueThumbnail extends StatelessWidget {
  const _TissueThumbnail({required this.wound});

  final WoundImageModel wound;

  @override
  Widget build(BuildContext context) {
    final at = wound.createdAt;
    final tag = 'tissue_dash_${wound.originalImageName}';
    return GestureDetector(
      onTap: () {
        final url = wound.tissueUrl;
        if (url == null) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => FullScreenImageViewer(imageUrl: url, tag: tag)),
        );
      },
      child: Column(
        children: [
          Expanded(
            child: Hero(
              tag: tag,
              child: ClipRRect(
                borderRadius: AppRadii.mdAll,
                child: CachedNetworkImage(
                  imageUrl: wound.tissueUrl!,
                  width: 90,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => const ColoredBox(
                    color: AppColors.surfaceSubtle,
                    child: SizedBox(
                      width: 90,
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  ),
                  errorWidget: (_, _, _) => const ColoredBox(
                    color: AppColors.surfaceSubtle,
                    child: SizedBox(
                      width: 90,
                      child: Icon(Icons.broken_image_outlined, color: AppColors.textDisabled),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (at != null)
            Text(formatDayMonth(at), style: AppTypography.labelSm.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
