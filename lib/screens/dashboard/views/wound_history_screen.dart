import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:verdasense/components/my_app_bar.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:wound_repository/wound_repository.dart';

class WoundHistoryScreen extends StatelessWidget {
  const WoundHistoryScreen({
    super.key,
    required this.woundType,
    required this.wounds,
  });

  final String woundType;
  final List<WoundImageModel> wounds; // expected newest-first

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MyAppBar(title: '$woundType – Records'),
      body: wounds.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_outlined, size: 56, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('No records found',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: wounds.length,
              itemBuilder: (context, index) {
                return _WoundHistoryCard(
                  wound: wounds[index],
                  index: wounds.length - index,
                );
              },
            ),
    );
  }
}

class _WoundHistoryCard extends StatelessWidget {
  const _WoundHistoryCard({
    required this.wound,
    required this.index,
  });

  final WoundImageModel wound;
  final int index;

  static double _calculateArea(WoundImageModel wound) {
    if (wound.boxes.isEmpty) return 0;
    double totalPixelArea = 0;
    for (final box in wound.boxes) {
      totalPixelArea += box.width * box.height;
    }
    if (wound.pixelsPerCm != null && wound.pixelsPerCm! > 0) {
      final ppc = wound.pixelsPerCm!;
      return totalPixelArea / (ppc * ppc);
    }
    return totalPixelArea;
  }

  @override
  Widget build(BuildContext context) {
    final dateStr = wound.createdAt != null
        ? DateFormat('dd MMM yyyy, HH:mm')
            .format(wound.createdAt!.toLocal())
        : 'Unknown date';

    final area = _calculateArea(wound);
    final hasCalibration =
        wound.pixelsPerCm != null && wound.pixelsPerCm! > 0;
    final areaStr = hasCalibration
        ? '${area.toStringAsFixed(2)} cm²'
        : 'Area: ${area.toStringAsFixed(0)} px² (uncalibrated)';

    final heroTag = 'history_wound_${wound.originalImageName}_$index';
    final tissueHeroTag = 'history_tissue_${wound.originalImageName}_$index';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Assessment $index',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const Spacer(),
                Text(dateStr,
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Images row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                // Wound image
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Wound Image',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FullScreenImageViewer(
                              imageUrl: wound.imageUrl,
                              tag: heroTag,
                            ),
                          ),
                        ),
                        child: Hero(
                          tag: heroTag,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: CachedNetworkImage(
                              imageUrl: wound.imageUrl,
                              height: 110,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                height: 110,
                                color: Colors.grey.shade100,
                                child: const Center(
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                ),
                              ),
                              errorWidget: (_, __, ___) => Container(
                                height: 110,
                                color: Colors.grey.shade100,
                                child: Icon(Icons.broken_image,
                                    color: Colors.grey.shade400),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Tissue image
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tissue Classification',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      wound.tissueUrl != null
                          ? GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FullScreenImageViewer(
                                    imageUrl: wound.tissueUrl!,
                                    tag: tissueHeroTag,
                                  ),
                                ),
                              ),
                              child: Hero(
                                tag: tissueHeroTag,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: CachedNetworkImage(
                                    imageUrl: wound.tissueUrl!,
                                    height: 110,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    placeholder: (_, __) => Container(
                                      height: 110,
                                      color: Colors.grey.shade100,
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      ),
                                    ),
                                    errorWidget: (_, __, ___) => Container(
                                      height: 110,
                                      color: Colors.grey.shade100,
                                      child: Icon(Icons.broken_image,
                                          color: Colors.grey.shade400),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : Container(
                              height: 110,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text('Not available',
                                    style: TextStyle(
                                        color: Colors.grey.shade400,
                                        fontSize: 11)),
                              ),
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Stats row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                const Divider(height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _StatChip(
                      icon: Icons.straighten,
                      label: areaStr,
                    ),
                    const SizedBox(width: 8),
                    _StatChip(
                      icon: Icons.smart_toy_outlined,
                      label: 'Recommendation: coming soon',
                      subtle: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    this.subtle = false,
  });

  final IconData icon;
  final String label;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon,
              size: 14,
              color: subtle ? Colors.grey.shade400 : Colors.grey.shade600),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: subtle ? Colors.grey.shade400 : Colors.grey.shade700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
