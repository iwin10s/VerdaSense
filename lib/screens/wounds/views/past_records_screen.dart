import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/upload/upload_flow.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/screens/wounds/blocs/past_records_bloc.dart';
import 'package:verdasense/screens/wounds/widgets/wound_site_list_card.dart';
import 'package:verdasense/theme/app_spacing.dart';

/// Wounds tab (component_inventory.md §6 My Wounds, R3, decision AJ): one row
/// per wound site, opening its detail. The shell provides [PastRecordsBloc],
/// the top bar and the refresh on tab switch / return.
class PastRecordsScreen extends StatelessWidget {
  const PastRecordsScreen({super.key});

  static bool _isBusy(PastRecordsState s) => s.status == PastRecordsStatus.loading;
  static bool _isDone(PastRecordsState s) =>
      s.status == PastRecordsStatus.success || s.status == PastRecordsStatus.failure;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<PastRecordsBloc>();

    Future<void> refresh() {
      final done = waitForReload(bloc.stream, isBusy: _isBusy, isDone: _isDone);
      bloc.add(const PastRecordsStarted());
      return done;
    }

    return BlocConsumer<PastRecordsBloc, PastRecordsState>(
      // A failed refresh with a list showing keeps the list and says so.
      listenWhen: (prev, curr) =>
          prev.status != PastRecordsStatus.failure &&
          curr.status == PastRecordsStatus.failure &&
          curr.sites.isNotEmpty,
      listener: (context, state) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(kRefreshFailedMessage))),
      builder: (context, state) {
        final sites = state.sites;
        final hasSites = sites.isNotEmpty;
        final loading = !hasSites &&
            (state.status == PastRecordsStatus.initial ||
                state.status == PastRecordsStatus.loading);
        final failed = !hasSites && state.status == PastRecordsStatus.failure;

        return RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.md,
              AppSpacing.pageMargin,
              AppSpacing.xl,
            ),
            children: [
              if (loading)
                const AppCard(
                  child: StateView(
                    kind: StateViewKind.loading,
                    title: 'Loading your wounds…',
                  ),
                )
              else if (failed)
                AppCard(
                  child: StateView(
                    kind: StateViewKind.error,
                    title: "Couldn't load your wounds",
                    message: 'Check your connection and try again.',
                    actionLabel: 'Try again',
                    onAction: () => bloc.add(const PastRecordsStarted()),
                  ),
                )
              else if (!hasSites)
                AppCard(
                  child: StateView(
                    kind: StateViewKind.empty,
                    icon: Icons.healing_outlined,
                    title: 'No wounds yet',
                    message: 'Take a photo of your wound to start tracking it.',
                    actionLabel: 'New wound check',
                    onAction: () => openUploadFlow(context),
                  ),
                )
              else ...[
                SectionHeader(
                  title: 'Your wounds (${sites.length})',
                  style: SectionHeaderStyle.overline,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < sites.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpacing.smd),
                  WoundSiteListCard(
                    site: sites[i],
                    onRetry: () => bloc.add(const PastRecordsStarted()),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => WoundDetailScreen(woundSite: sites[i].site),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
