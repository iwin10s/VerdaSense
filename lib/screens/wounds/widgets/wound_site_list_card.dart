import 'package:flutter/material.dart';

import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/wound_sites.dart';

/// One wound site on the Wounds tab (Stitch "My Wounds", decisions AJ / AO):
/// the latest check's photo (16:10), the site name, "Latest check: [date]"
/// and the latest area, opening the wound's detail. The whole card is one
/// tap target; the photo never opens the viewer.
class WoundSiteListCard extends StatelessWidget {
  const WoundSiteListCard({super.key, required this.site, required this.onTap, this.onRetry});

  final WoundSiteSummary site;
  final VoidCallback onTap;

  /// Reloads the list when the photo fails to load (fresh signed links).
  final VoidCallback? onRetry;

  /// The area as shown: "approx." for box areas, px² when uncalibrated,
  /// "—" when the check has nothing measured.
  static String areaTextOf(WoundSiteSummary site) {
    final area = site.latestArea;
    return formatArea(
      hasMeasuredArea(site.latestCheck) ? area.value : null,
      calibrated: area.calibrated,
      approximate: area.approximate,
    );
  }

  /// What screen readers hear for the area.
  static String spokenAreaOf(WoundSiteSummary site) {
    final text = areaTextOf(site);
    return text == kMissingNumber ? 'Area not available' : 'Area ${spokenArea(text)}';
  }

  @override
  Widget build(BuildContext context) {
    final name = woundSiteLabel(site.site);
    final latest = site.latestCheck;
    final at = latest.createdAt;
    final dateLine = at == null ? null : 'Latest check: ${formatDate(at)}';
    return AppCard(
      padding: AppCardPadding.none,
      onTap: onTap,
      // One node: name, date and area (the photo's label would repeat them).
      semanticLabel: [name, ?dateLine, spokenAreaOf(site)].join(', '),
      // The card's own label is the only node; the photo and the row would
      // repeat it. (Photo "Try again" is touch only; screen-reader users
      // reload with pull to refresh.)
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WoundImageFrame(
              imageUrl: latest.imageUrl,
              cacheKey: woundImageCacheKey(latest),
              aspectRatio: 16 / 10,
              fit: BoxFit.cover,
              semanticLabel: 'Latest photo of $name',
              onRetry: onRetry,
            ),
            ListRow(
              title: name,
              subtitle: dateLine,
              value: areaTextOf(site),
              valueSemanticsLabel: spokenAreaOf(site),
              showChevron: true,
            ),
          ],
        ),
      ),
    );
  }
}
