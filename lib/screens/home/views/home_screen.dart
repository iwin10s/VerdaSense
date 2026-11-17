import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/screens/home/app_tab.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:verdasense/screens/home/home_greeting.dart';
import 'package:verdasense/screens/home/refresh_feedback.dart';
import 'package:verdasense/screens/shared/area_mapping.dart';
import 'package:verdasense/screens/home/widgets/greeting_card.dart';
import 'package:verdasense/screens/home/widgets/next_appointment_section.dart';
import 'package:verdasense/screens/home/widgets/wound_summary_card.dart';
import 'package:verdasense/screens/home/wound_sites.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/upload/upload_flow.dart';
import 'package:verdasense/screens/wound_detail/views/wound_detail_screen.dart';
import 'package:verdasense/theme/app_spacing.dart';

import 'app_shell.dart';

/// Home tab (component_inventory.md §6 Home, R2, decision AI).
///
/// Returning patient: greeting, wound carousel, AI caption, "New wound
/// check", next appointment. New patient: welcome, "Take first photo" card,
/// next appointment. Plus loading and error states (not in Stitch).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.clock = DateTime.now});

  /// The device clock, for the time-of-day greeting and the appointment's
  /// "Today" (replaceable in tests).
  final DateTime Function() clock;

  static const String newWoundCheckLabel = 'New wound check';
  static const String aiCaption = kAiMeasuredCaption;
  static const String newPatientMessage =
      "You haven't recorded any wounds yet. Start your first wound check to begin tracking it.";

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

// Refresh on return from a pushed screen is done by the shell, the only
// RouteAware listener (decision AJ).
class _HomeScreenState extends State<HomeScreen> {
  static bool _isBusy(HomeState s) => s.status == HomeStatus.loading;
  static bool _isDone(HomeState s) =>
      s.status == HomeStatus.success || s.status == HomeStatus.failure;

  void _refresh() => context.read<HomeBloc>().add(const HomeRefreshRequested());

  /// Pull to refresh: the spinner stays until the reload finishes.
  Future<void> _refreshAndWait() {
    final bloc = context.read<HomeBloc>();
    final done = waitForReload(bloc.stream, isBusy: _isBusy, isDone: _isDone);
    bloc.add(const HomeRefreshRequested());
    return done;
  }

  void _openSite(WoundSiteSummary site) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WoundDetailScreen(woundSite: site.site)),
    );
  }

  void _openAppointments() => AppShell.of(context)?.switchTab(AppTab.appointments);

  void _openBook() => AppShell.of(context)?.openBookAppointment(context);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<HomeBloc, HomeState>(
      // A failed refresh with wounds showing keeps them and says so.
      listenWhen: (prev, curr) =>
          prev.status != HomeStatus.failure &&
          curr.status == HomeStatus.failure &&
          curr.sites.isNotEmpty,
      listener: (context, _) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text(kRefreshFailedMessage))),
      builder: (context, home) {
        return BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, profile) {
            final name = profile.name.trim().isEmpty ? null : profile.name.trim();
            final hasSites = home.sites.isNotEmpty;
            final loading = !hasSites &&
                (home.status == HomeStatus.initial || home.status == HomeStatus.loading);
            final failed = !hasSites && home.status == HomeStatus.failure;
            final newPatient = !hasSites && !loading && !failed;
            final lastCheck = home.lastCheckAt;
            final next = home.nextAppointment;

            final greeting = newPatient
                ? GreetingCard(
                    title: greetingWithName('Welcome', name),
                    message: HomeScreen.newPatientMessage,
                  )
                : GreetingCard(
                    title: greetingWithName(greetingFor(widget.clock()), name),
                    message: hasSites && lastCheck != null
                        ? 'Last check: ${formatDate(lastCheck)}'
                        : null,
                  );

            return RefreshIndicator(
              onRefresh: _refreshAndWait,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageMargin,
                  AppSpacing.md,
                  AppSpacing.pageMargin,
                  AppSpacing.xl,
                ),
                children: [
                  greeting,
                  const SizedBox(height: AppSpacing.md),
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
                        onAction: _refresh,
                      ),
                    )
                  else if (newPatient)
                    AppCard(
                      child: StateView(
                        kind: StateViewKind.empty,
                        icon: Icons.photo_camera_outlined,
                        title: 'Start tracking your wound',
                        message:
                            'Take a photo and VerdaSense will measure the wound and track how it changes over time.',
                        actionLabel: 'Take first photo',
                        onAction: () => openUploadFlow(context),
                      ),
                    )
                  else ...[
                    SectionHeader(
                      title: 'Monitored wounds',
                      trailingText:
                          home.sites.length == 1 ? '1 wound' : '${home.sites.length} wounds',
                    ),
                    const SizedBox(height: AppSpacing.smd),
                    WoundSummaryCarousel(sites: home.sites, onOpen: _openSite, now: widget.clock()),
                    const SizedBox(height: AppSpacing.smd),
                    const InfoBanner(
                      message: HomeScreen.aiCaption,
                      layout: InfoBannerLayout.caption,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: HomeScreen.newWoundCheckLabel,
                      leading: const Icon(Icons.photo_camera_outlined),
                      onPressed: () => openUploadFlow(context),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  NextAppointmentSection(
                    appointment: next,
                    clinic: home.clinic,
                    now: widget.clock(),
                    onView: _openAppointments,
                    onBook: _openBook,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
