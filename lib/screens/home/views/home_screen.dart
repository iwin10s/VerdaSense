import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/widgets/compare_picker.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:verdasense/screens/home/wound_sites.dart';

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
                                      color: Colors.black.withValues(alpha: 0.05),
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
                                  _RecordsPreview(sites: homeState.sites),
                              ],
                            ),
                          ),

                          // Tab 2: Comparison (moved to compare_picker.dart, Batch IA-3)
                          const ComparePicker(),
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
            color: Colors.black.withValues(alpha: 0.05),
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
            color: Colors.black.withValues(alpha: 0.05),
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
  final List<WoundSiteSummary> sites;
  const _RecordsPreview({required this.sites});

  @override
  Widget build(BuildContext context) {
    if (sites.isEmpty) {
      return const _PlaceholderPanel(height: 140, label: 'No records yet');
    }


    return SizedBox(
      height: 150,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: sites.length,
        itemBuilder: (context, index) {
          final site = sites[index];
          final type = site.site;
          final latestRecord = site.latestCheck;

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
              margin: EdgeInsets.only(right: index < sites.length - 1 ? 12 : 0),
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
                            color: Colors.black.withValues(alpha: 0.05),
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
                                    color: Colors.black.withValues(alpha: 0.2),
                                  ),
                                  Center(
                                    child: Icon(Icons.folder, color: Colors.white.withValues(alpha: 0.8), size: 48),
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
                                    '${site.checkCount} records',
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
