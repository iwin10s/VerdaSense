import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:appointment_repository/appointment_repository.dart';
import 'package:user_repository/user_repository.dart';
import 'package:home_repository/home_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/components/components.dart';
import 'package:verdasense/diagnostics/perf_log.dart';
import 'package:verdasense/screens/home/app_tab.dart';
import 'package:verdasense/screens/home/views/home_screen.dart';
import 'package:verdasense/main.dart' show routeObserver;
import 'package:verdasense/screens/upload/upload_flow.dart';
import 'package:verdasense/screens/wounds/blocs/past_records_bloc.dart';
import 'package:verdasense/screens/wounds/views/past_records_screen.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:wound_repository/wound_repository.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/views/profile_screen.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_bloc.dart';
import 'package:verdasense/screens/appointment/blocs/appointment_event.dart';
import 'package:verdasense/screens/appointment/views/appointment_main_screen.dart';
import 'package:verdasense/screens/appointment/views/book_appointment_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();

  /// Screen-reader label of the top-bar avatar ("Profile" is the nav tab).
  static const String avatarSemanticLabel = 'View profile';

  /// The Wounds tab's top-bar action.
  static const String newWoundLabel = 'New wound';

  /// The Appointments tab's top-bar action (decided: no FAB).
  static const String bookLabel = 'Book';

  static _AppShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<_AppShellState>();
}

class _AppShellState extends State<AppShell> with RouteAware {
  AppTab _tab = AppTab.home;
  late final List<Widget> _tabs;

  /// Home's bloc, kept so switching back to Home can refresh it (realtime is
  /// off, so a booking made on another tab wouldn't show otherwise).
  HomeBloc? _homeBloc;

  /// The Wounds tab's bloc, refreshed the same way (decision AJ).
  PastRecordsBloc? _woundsBloc;

  /// The Appointments tab's bloc. Held here so it reloads when the tab is
  /// shown or Book / Reschedule closes, and so Book gets the clinic details.
  AppointmentBloc? _appointmentBloc;

  /// Opens the Book screen. [context] must be under ProfileBloc (any tab's
  /// context is). Coming back refreshes the current tab (didPopNext), so the
  /// list shows the new booking (decision AQ).
  void openBookAppointment(BuildContext context) => _pushBook(context.read<ProfileBloc>().state);

  /// Opens the same screen to move [appointment] (8e, decision AR).
  void openReschedule(BuildContext context, Appointment appointment) =>
      _pushBook(context.read<ProfileBloc>().state, rescheduling: appointment);

  void _pushBook(ProfileState profile, {Appointment? rescheduling}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookAppointmentScreen(
          rescheduling: rescheduling,
          patientName: profile.name,
          patientEmail: profile.email,
          patientPhone: profile.phone,
          clinic: _appointmentBloc?.state.clinic,
        ),
      ),
    );
  }

  void switchTab(AppTab tab) {
    if (tab != _tab) {
      PerfLog.start('Tab ${tab.name}');
      _refresh(tab);
    }
    setState(() {
      _tab = tab;
    });
  }

  /// Re-reads [tab]'s data (realtime is off).
  void _refresh(AppTab tab) {
    switch (tab) {
      case AppTab.home:
        _homeBloc?.add(const HomeRefreshRequested());
      case AppTab.wounds:
        _woundsBloc?.add(const PastRecordsStarted());
      case AppTab.appointments:
        _appointmentBloc?.add(const AppointmentFetchRequested());
      case AppTab.profile:
        break;
    }
  }

  // The shell is the only RouteAware listener (decision AJ): coming back
  // from a pushed screen (upload flow, wound detail…) refreshes the active
  // tab only.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) routeObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _refresh(_tab);

  static const List<AppNavItem> _navItems = [
    AppNavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
    AppNavItem(icon: Icons.healing_outlined, activeIcon: Icons.healing, label: 'Wounds'),
    AppNavItem(icon: Icons.event_outlined, activeIcon: Icons.event, label: 'Appointments'),
    AppNavItem(icon: Icons.person_outline, activeIcon: Icons.person, label: 'Profile'),
  ];

  @override
  void initState() {
    super.initState();
    PerfLog.start('Launch (Home)');

    // Both blocs use a two-trigger pattern: app_view.dart listener fires first,
    // then this postFrameCallback fires as the guaranteed fallback once the
    // shell is mounted with the confirmed authenticated user.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AnalysisBloc>().add(const AnalysisStarted());
        context.read<DashboardBloc>().add(const DashboardStarted());
      }
    });

    _tabs = [
      Builder(
        builder: (context) {
          return BlocProvider(
            create: (_) => _homeBloc = HomeBloc(
              homeRepository: SupabaseHomeRepo(
                woundRepository: context.read<WoundRepository>(),
              ),
              appointmentRepository: context.read<AppointmentRepository>(),
            )..add(const HomeStarted()),
            child: const HomeScreen(),
          );
        },
      ),
      Builder(
        builder: (context) {
          return BlocProvider(
            create: (_) => _woundsBloc = PastRecordsBloc(
              woundRepository: context.read<WoundRepository>(),
            )..add(const PastRecordsStarted()),
            child: const PastRecordsScreen(),
          );
        },
      ),
      Builder(
        builder: (context) {
          return BlocProvider(
            create: (_) => _appointmentBloc = AppointmentBloc(
              appointmentRepository: context.read<AppointmentRepository>(),
            )..add(const AppointmentFetchRequested()),
            child: AppointmentMainScreen(
              onBook: () => openBookAppointment(context),
              onReschedule: (appointment) => openReschedule(context, appointment),
            ),
          );
        },
      ),
      Builder(
        builder: (context) {
          return const ProfileScreen();
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Temporary perf mark (debug only): Home after signing in (cold run).
    return BlocListener<AuthenticationBloc, AuthenticationState>(
      listenWhen: (prev, curr) =>
          prev.status != curr.status && curr.status == AuthenticationStatus.authenticated,
      listener: (_, _) => PerfLog.start('Signed in (Home)'),
      child: _authGate(),
    );
  }

  Widget _authGate() {
    return BlocBuilder<AuthenticationBloc, AuthenticationState>(
      builder: (context, state) {
        if (state.status == AuthenticationStatus.unauthenticated) {
          return BlocProvider(
            create: (context) => SignInBloc(context.read<AuthenticationBloc>().userRepository),
            child: const SignInScreen(),
          );
        }
        
        final user = state.user;

        return BlocProvider(
          create: (context) => ProfileBloc(
            userRepository: context.read<AuthenticationBloc>().userRepository,
          )..add(ProfileStarted(user ?? MyUser.empty)),
          child: BlocListener<AuthenticationBloc, AuthenticationState>(
            listener: (context, authState) {
              if (authState.status == AuthenticationStatus.authenticated && authState.user != null) {
                context.read<ProfileBloc>().add(ProfileStarted(authState.user!));
              }
            },
            child: BlocBuilder<ProfileBloc, ProfileState>(
              builder: (context, profileState) {
                return Scaffold(
                  appBar: _topBarFor(_tab, profileState),
                  body: IndexedStack(index: _tab.index, children: _tabs),
                  bottomNavigationBar: AppBottomNav(
                    items: _navItems,
                    currentIndex: _tab.index,
                    onSelected: (i) => switchTab(AppTab.values[i]),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// Home: brand bar. Other tabs: their title. The avatar opens Profile and
  /// isn't shown on Profile itself (decision AH).
  PreferredSizeWidget _topBarFor(AppTab tab, ProfileState profile) {
    if (tab == AppTab.profile) return AppTopBar.title(title: _titleFor(tab));
    final avatar = AppAvatar(
      name: profile.name,
      image: _avatarImage(profile),
      onTap: () => switchTab(AppTab.profile),
      semanticLabel: AppShell.avatarSemanticLabel,
    );
    return switch (tab) {
      AppTab.home => AppTopBar.brand(actions: [avatar]),
      // "New wound" starts the upload flow with no site chosen (decision AJ).
      AppTab.wounds => AppTopBar.title(title: _titleFor(tab), actions: [
          AppButton(
            label: AppShell.newWoundLabel,
            leading: const Icon(Icons.add),
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.compact,
            expand: false,
            onPressed: () => openUploadFlow(context),
          ),
          avatar,
        ]),
      AppTab.appointments => AppTopBar.title(title: _titleFor(tab), actions: [
          AppButton(
            label: AppShell.bookLabel,
            leading: const Icon(Icons.add),
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.compact,
            expand: false,
            onPressed: () => _pushBook(profile),
          ),
          avatar,
        ]),
      _ => AppTopBar.title(title: _titleFor(tab), actions: [avatar]),
    };
  }

  /// A just-picked photo (while it uploads), else the signed URL. Cached by
  /// URL, never by storage path: profile photos are upserted to a fixed path
  /// (decision AG).
  static ImageProvider? _avatarImage(ProfileState profile) {
    final local = profile.localImagePath;
    if (local != null) return FileImage(File(local));
    final url = profile.profileImageUrl;
    if (url != null && url.isNotEmpty) return CachedNetworkImageProvider(url);
    return null;
  }

  String _titleFor(AppTab tab) => switch (tab) {
        AppTab.home => 'Home',
        AppTab.wounds => 'Wounds',
        AppTab.appointments => 'Appointments',
        AppTab.profile => 'Profile',
      };
}
