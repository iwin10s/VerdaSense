import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/dashboard/views/wound_history_screen.dart';
import 'package:wound_repository/wound_repository.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, this.showSiteSelector = true});

  /// False inside the wound detail container, where the site is fixed.
  final bool showSiteSelector;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardBloc, DashboardState>(
      builder: (context, state) {
        if (state.status == DashboardStatus.loading &&
            state.allWounds.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.status == DashboardStatus.failure) {
          return _FailureView(errorMessage: state.errorMessage);
        }

        return RefreshIndicator(
          onRefresh: () async {
            context
                .read<DashboardBloc>()
                .add(const DashboardRefreshRequested());
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                if (showSiteSelector && state.woundTypes.isNotEmpty) ...[
                  _WoundTypeSelector(
                    woundTypes: state.woundTypes,
                    selectedType: state.selectedWoundType,
                    onTypeSelected: (type) => context
                        .read<DashboardBloc>()
                        .add(DashboardWoundTypeSelected(type)),
                  ),
                  const SizedBox(height: 24),
                ],
                if (state.allWounds.isEmpty)
                  const _EmptyDashboard()
                else ...[
                  _SectionHeader(title: 'Healing Progress'),
                  const SizedBox(height: 4),
                  Text(
                    _areaSubtitle(state.filteredWounds),
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  _WoundAreaChart(wounds: state.filteredWounds),
                  const SizedBox(height: 28),
                  _SectionHeader(title: 'Tissue Analysis'),
                  const SizedBox(height: 12),
                  _TissueTimeline(wounds: state.filteredWounds),
                  const SizedBox(height: 28),
                  _SectionHeader(title: 'Latest Wound Information'),
                  const SizedBox(height: 12),
                  _LatestWoundCard(
                    wound: state.filteredWounds.isNotEmpty
                        ? state.filteredWounds.last
                        : null,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: state.filteredWounds.isNotEmpty
                          ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => WoundHistoryScreen(
                                    woundSite: state.selectedWoundType ??
                                        kDefaultWoundSite,
                                  ),
                                ),
                              )
                          : null,
                      icon: const Icon(Icons.history),
                      label: const Text('View All Records'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _areaSubtitle(List<WoundImageModel> wounds) {
    final calibrated =
        wounds.any((w) => w.pixelsPerCm != null && w.pixelsPerCm! > 0);
    return calibrated ? 'Wound area in cm²' : 'Wound area (bounding box, pixels²)';
  }
}

// ---------------------------------------------------------------------------
// Wound type selector
// ---------------------------------------------------------------------------

class _WoundTypeSelector extends StatelessWidget {
  const _WoundTypeSelector({
    required this.woundTypes,
    required this.selectedType,
    required this.onTypeSelected,
  });

  final List<String> woundTypes;
  final String? selectedType;
  final ValueChanged<String> onTypeSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: woundTypes.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final type = woundTypes[index];
          final isSelected = type == selectedType;
          return GestureDetector(
            onTap: () => onTypeSelected(type),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? Colors.black : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                type,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.black,
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Section header
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
    );
  }
}

// ---------------------------------------------------------------------------
// Empty dashboard
// ---------------------------------------------------------------------------

class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(Icons.monitor_heart_outlined,
              size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            'No wound assessments yet',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            'Upload a wound image to start tracking your healing progress.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Wound area progress chart
// ---------------------------------------------------------------------------

class _WoundAreaChart extends StatelessWidget {
  const _WoundAreaChart({required this.wounds});

  final List<WoundImageModel> wounds;

  @override
  Widget build(BuildContext context) {
    if (wounds.isEmpty) {
      return _EmptyCard(
        height: 220,
        label: 'No wound records for this category',
      );
    }

    // Each check's own shown value (mask, or box "approx."), the same as on
    // Home, Wounds and Wound history. The line breaks where the method
    // changes instead of joining box to mask (Batch T-c, decision AL).
    final areas = [for (final w in wounds) checkArea(w)];
    final spots = [
      for (var i = 0; i < areas.length; i++) FlSpot(i.toDouble(), areas[i].value),
    ];
    final segments = [
      for (final run in sameSourceRuns(areas)) [for (final i in run) spots[i]],
    ];

    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final yPadding = maxY == minY ? (maxY == 0 ? 1.0 : maxY * 0.2) : (maxY - minY) * 0.2;

    return Container(
      height: 220,
      padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LineChart(
        LineChartData(
          minY: (minY - yPadding).clamp(0, double.infinity),
          maxY: maxY + yPadding,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yPadding > 0 ? yPadding : 1,
            getDrawingHorizontalLine: (value) => FlLine(
              color: Colors.grey.shade100,
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 52,
                getTitlesWidget: (value, meta) {
                  if (value == meta.max || value == meta.min) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      value < 1000
                          ? value.toStringAsFixed(1)
                          : '${(value / 1000).toStringAsFixed(0)}k',
                      style: TextStyle(
                          fontSize: 9, color: Colors.grey.shade500),
                      textAlign: TextAlign.right,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: wounds.length <= 6
                    ? 1
                    : (wounds.length / 5).ceilToDouble(),
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= wounds.length) {
                    return const SizedBox.shrink();
                  }
                  final date = wounds[index].createdAt;
                  if (date == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      DateFormat('MM/dd').format(date.toLocal()),
                      style: TextStyle(
                          fontSize: 9, color: Colors.grey.shade500),
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            for (final segment in segments)
            LineChartBarData(
              spots: segment,
              isCurved: segment.length > 2,
              color: const Color(0xFF2F7CA5),
              barWidth: 2.5,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, barData, index) =>
                    FlDotCirclePainter(
                  radius: 4,
                  color: const Color(0xFF2F7CA5),
                  strokeWidth: 2,
                  strokeColor: Colors.white,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: const Color(0xFF2F7CA5).withValues(alpha: 0.08),
              ),
            ),
          ],
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1A5F7A),
              getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
                final index = spot.x.toInt();
                if (index < 0 || index >= wounds.length) return null;
                final wound = wounds[index];
                final dateStr = wound.createdAt != null
                    ? DateFormat('MMM d, yyyy')
                        .format(wound.createdAt!.toLocal())
                    : '';
                final area = areas[index];
                final approx = area.approximate ? 'approx. ' : '';
                final areaStr = area.calibrated
                    ? '$approx${spot.y.toStringAsFixed(2)} cm²'
                    : '$approx${spot.y.toStringAsFixed(0)} px²';
                return LineTooltipItem(
                  '$dateStr\n$areaStr',
                  const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w500),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tissue analysis timeline
// ---------------------------------------------------------------------------

class _TissueTimeline extends StatelessWidget {
  const _TissueTimeline({required this.wounds});

  final List<WoundImageModel> wounds;

  @override
  Widget build(BuildContext context) {
    final woundsWithTissue =
        wounds.where((w) => w.tissueUrl != null).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline,
                  size: 16, color: Colors.amber.shade700),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tissue classification shown visually. Quantitative tissue percentages will be available in a future update.',
                  style: TextStyle(
                      fontSize: 11, color: Colors.amber.shade800),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Legend
        Row(
          children: [
            _TissueLegendDot(color: Colors.red, label: 'Granulation'),
            const SizedBox(width: 16),
            _TissueLegendDot(color: Colors.yellow.shade700, label: 'Slough'),
            const SizedBox(width: 16),
            _TissueLegendDot(color: Colors.grey.shade800, label: 'Necrotic'),
          ],
        ),
        const SizedBox(height: 12),
        if (woundsWithTissue.isEmpty)
          _EmptyCard(height: 120, label: 'No tissue images available yet')
        else
          SizedBox(
            height: 130,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: woundsWithTissue.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final wound = woundsWithTissue[index];
                return _TissueThumbnail(wound: wound);
              },
            ),
          ),
      ],
    );
  }
}

class _TissueLegendDot extends StatelessWidget {
  const _TissueLegendDot({required this.color, required this.label});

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
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}

class _TissueThumbnail extends StatelessWidget {
  const _TissueThumbnail({required this.wound});

  final WoundImageModel wound;

  @override
  Widget build(BuildContext context) {
    final dateStr = wound.createdAt != null
        ? DateFormat('MM/dd').format(wound.createdAt!.toLocal())
        : '';

    return GestureDetector(
      onTap: () {
        final url = wound.tissueUrl;
        if (url != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenImageViewer(
                imageUrl: url,
                tag: 'tissue_dash_${wound.originalImageName}',
              ),
            ),
          );
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Hero(
              tag: 'tissue_dash_${wound.originalImageName}',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: wound.tissueUrl!,
                  width: 90,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    width: 90,
                    color: Colors.grey.shade100,
                    child: const Center(
                      child:
                          CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    width: 90,
                    color: Colors.grey.shade100,
                    child: Icon(Icons.broken_image,
                        color: Colors.grey.shade400),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(dateStr,
              style: TextStyle(
                  fontSize: 10, color: Colors.grey.shade600)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Latest wound info card
// ---------------------------------------------------------------------------

class _LatestWoundCard extends StatelessWidget {
  const _LatestWoundCard({required this.wound});

  final WoundImageModel? wound;

  @override
  Widget build(BuildContext context) {
    if (wound == null) {
      return _EmptyCard(height: 140, label: 'No records for this category');
    }

    final dateStr = wound!.createdAt != null
        ? DateFormat('MMM d, yyyy – HH:mm')
            .format(wound!.createdAt!.toLocal())
        : '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wound image
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FullScreenImageViewer(
                    imageUrl: wound!.imageUrl,
                    tag: 'latest_dash_${wound!.originalImageName}',
                  ),
                ),
              );
            },
            child: Hero(
              tag: 'latest_dash_${wound!.originalImageName}',
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: CachedNetworkImage(
                  imageUrl: wound!.imageUrl,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(
                    height: 200,
                    color: Colors.grey.shade100,
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (_, __, ___) => Container(
                    height: 200,
                    color: Colors.grey.shade100,
                    child: Icon(Icons.broken_image,
                        size: 48, color: Colors.grey.shade400),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateStr,
                  style: TextStyle(
                      color: Colors.grey.shade600, fontSize: 12),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                const Text(
                  'AI Dressing Recommendation',
                  style: TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.smart_toy_outlined,
                          size: 18, color: Colors.grey.shade500),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'No recommendation available yet. This feature will be integrated soon.',
                          style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 13,
                              fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared empty / error cards
// ---------------------------------------------------------------------------

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.height, required this.label});

  final double height;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _FailureView extends StatelessWidget {
  const _FailureView({this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline,
                size: 56, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            const Text('Failed to load dashboard',
                style:
                    TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
            const SizedBox(height: 8),
            Text(errorMessage ?? 'An unknown error occurred',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.grey.shade600, fontSize: 13)),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => context
                  .read<DashboardBloc>()
                  .add(const DashboardRefreshRequested()),
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
