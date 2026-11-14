import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_state.dart';
import 'package:verdasense/screens/comparison/views/comparison_history_screen.dart';
import 'package:verdasense/screens/comparison/views/comparison_results_screen.dart';
import 'package:wound_repository/wound_repository.dart';

/// The A/B comparison picker: two image slots, Compare Now, and the recent
/// comparison results. Moved as is from Home's "Comparison" tab (Batch IA-3)
/// so the wound detail container's Compare tab can host it; Home's own
/// section helpers were replaced by SectionHeader and StateView.
///
/// Reads the nearest [ComparisonBloc]: start it with
/// `ComparisonStarted(woundType: site)` to limit the picker and the history
/// to one wound site. Replaced by the Compare rebuild (Batch 7).
class ComparePicker extends StatelessWidget {
  const ComparePicker({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ComparisonBloc, ComparisonState>(
      builder: (context, comparisonState) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(title: 'Compare Wounds'),
              const SizedBox(height: 12),
              // Image A Selection
              _WoundSelectionCard(
                label: 'Select Image A',
                wound: comparisonState.woundA,
                onTap: () => _showWoundSelectionDialog(
                  context,
                  (w) => context.read<ComparisonBloc>().add(
                    ComparisonWoundASelected(w),
                  ),
                  comparisonState.woundB,
                ),
                onClear: () => context.read<ComparisonBloc>().add(
                  const ComparisonWoundADeselected(),
                ),
              ),
              const SizedBox(height: 12),
              // Image B Selection
              _WoundSelectionCard(
                label: 'Select Image B',
                wound: comparisonState.woundB,
                onTap: () => _showWoundSelectionDialog(
                  context,
                  (w) => context.read<ComparisonBloc>().add(
                    ComparisonWoundBSelected(w),
                  ),
                  comparisonState.woundA,
                ),
                onClear: () => context.read<ComparisonBloc>().add(
                  const ComparisonWoundBDeselected(),
                ),
              ),
              const SizedBox(height: 16),
              // Compare Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed:
                      (comparisonState.woundA != null &&
                          comparisonState.woundB != null)
                      ? () {
                          context.read<ComparisonBloc>().add(
                            const ComparisonCompareRequested(),
                          );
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                  child: const Text(
                    'Compare Now',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              SectionHeader(
                title: 'Recent Comparison Results',
                actionLabel: 'View all',
                onAction: () {
                  final bloc = context.read<ComparisonBloc>();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => BlocProvider.value(
                        value: bloc,
                        child: const ComparisonHistoryScreen(),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              if (!comparisonState.comparisonsLoaded)
                const StateView(
                  kind: StateViewKind.loading,
                  title: 'Loading results…',
                )
              else if (comparisonState.comparisonsError != null)
                const StateView(
                  kind: StateViewKind.error,
                  title: "Couldn't load comparisons",
                )
              else
                _ComparisonsPreview(comparisons: comparisonState.comparisons),
            ],
          ),
        );
      },
    );
  }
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
                .where(
                  (w) => w.originalImageName != excludeWound?.originalImageName,
                )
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
                        color: Colors.grey.withValues(alpha: 0.3),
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
                            Icon(
                              Icons.image_not_supported_outlined,
                              size: 48,
                              color: Theme.of(context).colorScheme.outline,
                            ),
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
                              vertical: 8,
                              horizontal: 4,
                            ),
                            leading: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.outline.withValues(alpha: 0.2),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: wound.imageUrl.isNotEmpty
                                  ? CachedNetworkImage(
                                      key: ValueKey(wound.imageUrl),
                                      imageUrl: wound.imageUrl,
                                      fit: BoxFit.cover,
                                      placeholder: (context, url) =>
                                          const Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                      errorWidget: (context, url, error) =>
                                          Icon(
                                            Icons.broken_image,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.4),
                                          ),
                                    )
                                  : Icon(
                                      Icons.image,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: 0.4),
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

// Display a preview of recent wound comparisons result
class _ComparisonsPreview extends StatelessWidget {
  final List<WoundComparisonModel> comparisons;
  const _ComparisonsPreview({required this.comparisons});

  @override
  Widget build(BuildContext context) {
    if (comparisons.isEmpty) {
      return const StateView(
        kind: StateViewKind.empty,
        title: 'No comparisons yet',
      );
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
                    color: Colors.black.withValues(alpha: 0.05),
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
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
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
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 48,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade400,
            ),
          ),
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
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outline.withValues(alpha: 0.2),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: CachedNetworkImage(
              imageUrl: wound!.imageUrl,
              fit: BoxFit.cover,
              placeholder: (context, url) =>
                  const Center(child: CircularProgressIndicator()),
              errorWidget: (context, url, error) =>
                  const Icon(Icons.broken_image),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      ],
    );
  }
}
