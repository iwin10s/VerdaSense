import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/wound_sites.dart';

/// One wound site on the Wounds tab (component_inventory.md R3, decision AJ):
/// thumbnail, name, latest check date and latest area, opening the wound's
/// detail. A row until Batch 7 turns it into the 16:10 photo card.
class WoundSiteListCard extends StatelessWidget {
  const WoundSiteListCard({super.key, required this.site, required this.onTap});

  final WoundSiteSummary site;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = woundSiteLabel(site.site);
    final latest = site.latestCheck;
    final at = latest.createdAt;
    final area = site.latestArea;
    final areaText =
        formatArea(area.value, calibrated: area.calibrated, approximate: area.approximate);
    return AppCard(
      padding: AppCardPadding.none,
      child: ListRow(
        // The row reads name, date and area; the photo's own label would
        // repeat the name.
        leading: ExcludeSemantics(
          child: WoundThumbnail(
            imageUrl: latest.imageUrl,
            cacheKey: woundImageCacheKey(latest),
            size: ThumbSize.lg,
            semanticLabel: 'Latest photo of $name',
          ),
        ),
        title: name,
        subtitle: at == null ? null : 'Latest check: ${formatDate(at)}',
        value: areaText,
        valueSemanticsLabel: spokenArea(areaText),
        onTap: onTap,
      ),
    );
  }
}
