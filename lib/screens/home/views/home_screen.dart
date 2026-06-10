import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/views/comparison_history_screen.dart';
import 'package:verdasense/screens/comparison/views/comparison_results_screen.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:wound_repository/wound_repository.dart';

import '../../../main.dart';
import 'app_shell.dart';
import 'past_records_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // This triggers when user navigates BACK to Home
  @override
  void didPopNext() {
    context.read<HomeBloc>().add(const HomeRefreshRequested());
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: BlocBuilder<HomeBloc, HomeState>(
        builder: (context, homeState) {
          return BlocBuilder<ComparisonBloc, ComparisonState>(
            builder: (context, comparisonState) {
              return RefreshIndicator(
                onRefresh: () async {
                  context.read<HomeBloc>().add(const HomeRefreshRequested());
                  context.read<ComparisonBloc>().add(const ComparisonStarted());
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),
                    const _GreetingHeader(),
                    const SizedBox(height: 16),
                    
                    // --- Custom TabBar ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(25),
                              ),
                              child: TabBar(
                                labelColor: Colors.black,
                                unselectedLabelColor: Colors.grey.shade600,
                                indicatorSize: TabBarIndicatorSize.tab,
                                indicator: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(25),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                dividerColor: Colors.transparent,
                                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                tabs: const [
                                  Tab(text: 'Overview'),
                                  Tab(text: 'Comparison'),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // --- Tab Views ---
                    Expanded(
                      child: TabBarView(
                        children: [
                          // Tab 1: Overview
                          SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _SectionTitle(title: 'Quick Actions'),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: _QuickActionCard(
                                    icon: Icons.camera_alt,
                                    title: 'Capture Wound',
                                    onTap: () {
                                      AppShell.of(context)?.switchTab(2);
                                    },
                                  ),
                                ),
                                const SizedBox(height: 24),
                                _SectionHeader(
                                  title: 'View Past Records',
                                  onViewAll: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const PastRecordsScreen(),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),
                                if (homeState.status == HomeStatus.loading && homeState.wounds.isEmpty)
                                  const _LoadingPanel(height: 140, label: 'Loading records...')
                                else if (homeState.status == HomeStatus.failure)
                                  _PlaceholderPanel(
                                    height: 140,
                                    label: homeState.errorMessage ?? 'Failed to load records',
                                  )
                                else
                                  _RecordsPreview(records: homeState.wounds),
                              ],
                            ),
                          ),

                          // Tab 2: Comparison
                          SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const _SectionTitle(title: 'Compare Wounds'),
                                const SizedBox(height: 12),
                                // Image A Selection
                                _WoundSelectionCard(
                                  label: 'Select Image A',
                                  wound: comparisonState.woundA,
                                  onTap: () => _showWoundSelectionDialog(
                                    context,
                                    (w) => context.read<ComparisonBloc>().add(ComparisonWoundASelected(w)),
                                    comparisonState.woundB,
                                  ),
                                  onClear: () => context.read<ComparisonBloc>().add(const ComparisonWoundADeselected()),
                                ),
                                const SizedBox(height: 12),
                                // Image B Selection
                                _WoundSelectionCard(
                                  label: 'Select Image B',
                                  wound: comparisonState.woundB,
                                  onTap: () => _showWoundSelectionDialog(
                                    context,
                                    (w) => context.read<ComparisonBloc>().add(ComparisonWoundBSelected(w)),
                                    comparisonState.woundA,
                                  ),
                                  onClear: () => context.read<ComparisonBloc>().add(const ComparisonWoundBDeselected()),
                                ),
                                const SizedBox(height: 16),
                                // Compare Button
                                SizedBox(
                                  width: double.infinity,
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: (comparisonState.woundA != null && comparisonState.woundB != null)
                                        ? () {
                                            context.read<ComparisonBloc>().add(const ComparisonCompareRequested());
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => BlocProvider.value(
                                                  value: context.read<ComparisonBloc>(),
                                                  child: const ComparisonResultsScreen(),
                                                ),
                                              ),
                                            );
                                          }
                                        : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.black,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                                    ),
                                    child: const Text('Compare Now', style: TextStyle(fontWeight: FontWeight.bold)),
                                  ),
                                ),
                                const SizedBox(height: 32),
                                
                                _SectionHeader(
                                  title: 'Recent Comparison Results',
                                  onViewAll: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => const ComparisonHistoryScreen(),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),
                                StreamBuilder<List<WoundComparisonModel>>(
                                  stream: context.read<WoundRepository>().getComparisons(),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState == ConnectionState.waiting) {
                                      return const _LoadingPanel(height: 140, label: 'Loading results...');
                                    }
                                    final comparisons = snapshot.data ?? [];
                                    return _ComparisonsPreview(comparisons: comparisons);
                                  },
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
            },
          );
        },
      ),
    );
  }

  void _showWoundSelectionDialog(
    BuildContext context,
    Function(WoundImageModel) onWoundSelected,
    WoundImageModel? excludeWound,
  ) {
    final comparisonBloc = context.read<ComparisonBloc>();
    comparisonBloc.add(const ComparisonWoundsRefreshed());

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (modalContext) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (sheetContext, scrollController) {
          return BlocBuilder<ComparisonBloc, ComparisonState>(
            bloc: comparisonBloc,
            builder: (context, state) {
              final availableWounds = state.availableWounds
                  .where((w) =>
                      w.originalImageName != excludeWound?.originalImageName)
                  .toList();

              return Container(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Select a wound image',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 16),

                    if (state.availableWounds.isEmpty &&
                        state.status == ComparisonStatus.loading)
                      const Expanded(
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (availableWounds.isEmpty)
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.image_not_supported_outlined,
                                  size: 48,
                                  color: Theme.of(context).colorScheme.outline),
                              const SizedBox(height: 16),
                              const Text("No available wounds found."),
                            ],
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.builder(
                          controller: scrollController,
                          itemCount: availableWounds.length,
                          itemBuilder: (context, index) {
                            final wound = availableWounds[index];
                            final dateFormat = DateFormat('MMM dd, yyyy');
                            final dateString = wound.createdAt != null
                                ? dateFormat.format(wound.createdAt!)
                                : 'Unknown date';

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                  vertical: 8, horizontal: 4),
                              leading: Container(
                                width: 60,
                                height: 60,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outline
                                        .withOpacity(0.2),
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: wound.imageUrl.isNotEmpty
                                    ? CachedNetworkImage(
                                        key: ValueKey(wound.imageUrl),
                                        imageUrl: wound.imageUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) => const Center(
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                        errorWidget: (context, url, error) => Icon(
                                          Icons.broken_image,
                                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                                        ),
                                      )
                                    : Icon(
                                        Icons.image,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withOpacity(0.4),
                                      ),
                              ),
                              title: const Text('Captured at'),
                              subtitle: Text(dateString),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () {
                                onWoundSelected(wound);
                                Navigator.of(context).pop();
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthenticationBloc, AuthenticationState>(
      builder: (context, state) {
        final name = state.user?.name.trim();
        final displayName = name == null || name.isEmpty ? 'there' : name;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello $displayName!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              Text(
                'How are you feeling today?',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onViewAll; // callback function
  const _SectionHeader({required this.title, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    // Arrange the widgets horizontally
    return Row(
      mainAxisAlignment: MainAxisAlignment
          .spaceBetween, // spaces the children to opposite ends of the row (left: title, right: View All)
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),

        // Detects taps & triggers the callback
        GestureDetector(
          onTap: onViewAll,
          child: Text(
            'View All >',
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

// TODO - put into widgets folder
// Displays a small card with an icon and title (Quick Actions section)
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Colors.black;
    // final backgroundColor = Theme.of(context).colorScheme.surface;
    return Material(
      color: Colors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(12),

      // Makes the card tappable, showing a ripple animation when pressed
      child: InkWell(
        borderRadius: BorderRadius.circular(
          12,
        ), // ensure the ripple stays within the rounded edges
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 12),

          // Arrange icon and text vertically
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 2),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderPanel extends StatelessWidget {
  final double height;
  final String label;
  const _PlaceholderPanel({required this.height, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Text(label, style: TextStyle(color: Colors.grey.shade600)),
      ),
    );
  }
}

class _LoadingPanel extends StatelessWidget {
  final double height;
  final String label;
  const _LoadingPanel({required this.height, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}

// Horizontal scrolling list of wound folders (View Past Records section)
class _RecordsPreview extends StatelessWidget {
  final List<WoundImageModel> records;
  const _RecordsPreview({required this.records});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return const _PlaceholderPanel(height: 140, label: 'No records yet');
    }

    // Group records by woundType
    final groupedWounds = <String, List<WoundImageModel>>{};
    for (final record in records) {
      final type = record.woundType ?? 'Default Wound';
      groupedWounds.putIfAbsent(type, () => []).add(record);
    }

    final woundTypes = groupedWounds.keys.toList();

    return SizedBox(
      height: 150,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: woundTypes.length,
        itemBuilder: (context, index) {
          final type = woundTypes[index];
          final folderRecords = groupedWounds[type]!;
          final latestRecord = folderRecords.first; // Already sorted descending

          return GestureDetector(
            onTap: () {
              // Navigate to PastRecordsScreen but filter by woundType
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PastRecordsScreen(initialWoundType: type),
                ),
              );
            },
            child: Container(
              width: 160,
              margin: EdgeInsets.only(right: index < woundTypes.length - 1 ? 12 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(12),
                                topRight: Radius.circular(12),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CachedNetworkImage(
                                    imageUrl: latestRecord.imageUrl,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      color: Colors.grey.shade200,
                                      child: const Center(
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) => Container(
                                      color: Colors.grey.shade200,
                                      child: const Icon(Icons.folder, color: Colors.grey),
                                    ),
                                  ),
                                  // Dark overlay for folder look
                                  Container(
                                    color: Colors.black.withOpacity(0.2),
                                  ),
                                  Center(
                                    child: Icon(Icons.folder, color: Colors.white.withOpacity(0.8), size: 48),
                                  )
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    type,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${folderRecords.length} records',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Display a preview of recent wound comparisons result
class _ComparisonsPreview extends StatelessWidget {
  final List<WoundComparisonModel> comparisons;
  const _ComparisonsPreview({required this.comparisons});

  @override
  Widget build(BuildContext context) {
    if (comparisons.isEmpty) {
      return const _PlaceholderPanel(height: 140, label: 'No comparisons yet');
    }
    return Column(
      children: [
        for (final comparison in comparisons.take(
          3,
        )) // limit to the first 3 comparisons
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              // Navigate to comparison results screen with saved comparison data
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BlocProvider(
                    create: (ctx) => ComparisonBloc(
                      woundRepository: ctx.read<WoundRepository>(),
                    )..add(ComparisonLoadFromHistory(comparison)),
                    child: const ComparisonResultsScreen(),
                  ),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.compare_arrows, color: Colors.blueGrey),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          comparison.createdAt != null
                              ? 'Comparison result on ${DateFormat('yyyy-MM-dd').format(comparison.createdAt!)}'
                              : 'Comparison result',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Size change: ${comparison.sizeChangePct.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _WoundSelectionCard extends StatelessWidget {
  const _WoundSelectionCard({
    required this.label,
    this.wound,
    required this.onTap,
    required this.onClear,
  });

  final String label;
  final WoundImageModel? wound;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: Card(
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: wound == null
                    ? _buildEmptyState(context)
                    : _buildSelectedState(context),
              ),
              if (wound != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: onClear,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_photo_alternate_outlined, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(label, style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey.shade400)),
        ],
      ),
    );
  }

  Widget _buildSelectedState(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.2)),
            ),
            clipBehavior: Clip.antiAlias,
            child: CachedNetworkImage(
                imageUrl: wound!.imageUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => const Center(child: CircularProgressIndicator()),
                errorWidget: (context, url, error) => const Icon(Icons.broken_image),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}
