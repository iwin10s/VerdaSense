import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:user_repository/user_repository.dart';
import 'package:home_repository/home_repository.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/blocs/theme_bloc/theme_bloc.dart';
import 'package:verdasense/components/main_bottom_nav.dart';
import 'package:verdasense/components/my_app_bar.dart';
import 'package:verdasense/screens/home/views/home_screen.dart';
import 'package:verdasense/screens/home/blocs/home_bloc.dart';
import 'package:verdasense/screens/upload/views/upload_main_screen.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/analysis/views/analysis_results_screen.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_bloc.dart';
import 'package:verdasense/screens/comparison/blocs/comparison_event.dart';
import 'package:verdasense/screens/comparison/views/compare_progress_screen.dart';
import 'package:verdasense/theme/app_gradients.dart';
import 'package:wound_repository/wound_repository.dart';
import 'package:verdasense/widgets/gradient_circle.dart';
import 'package:verdasense/screens/profile/blocs/profile_bloc.dart';
import 'package:verdasense/screens/profile/views/profile_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();

  static _AppShellState? of(BuildContext context) =>
      context.findAncestorStateOfType<_AppShellState>();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  late final List<Widget> _tabs;

  void switchTab(int index) {
    setState(() {
      _index = index;
    });
  }

  @override
  void initState() {
    super.initState();

    // Kick off AnalysisBloc data fetch on shell mount (user is authenticated at this point)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AnalysisBloc>().add(const AnalysisStarted());
      }
    });

    _tabs = [
      Builder(
        builder: (context) {
          return BlocProvider(
            create: (_) => HomeBloc(
              homeRepository: SupabaseHomeRepo(
                woundRepository: context.read<WoundRepository>(),
              ),
              // userId: userId,
            )..add(const HomeStarted()),
            child: const HomeScreen(),
          );
        },
      ),
      const UploadMainScreen(),
      const AnalysisResultsScreen(),
      Builder(
        builder: (context) {
          return BlocProvider(
            create: (_) =>
                ComparisonBloc(woundRepository: context.read<WoundRepository>())
                  ..add(const ComparisonStarted()),
            child: const CompareProgressScreen(),
          );
        },
      ),
      Builder(
        builder: (context) {
          final user = context.read<AuthenticationBloc>().state.user;
          return BlocProvider(
            create: (_) => ProfileBloc()..add(ProfileStarted(user ?? MyUser.empty)),
            child: const ProfileScreen(),
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Instead of BlocListener and manual navigation, rebuild based on auth state
    return BlocBuilder<AuthenticationBloc, AuthenticationState>(
      builder: (context, state) {
        if (state.status == AuthenticationStatus.unauthenticated) {
          // Show SignInScreen directly
          return BlocProvider(
            create: (context) =>
                SignInBloc(context.read<AuthenticationBloc>().userRepository),
            child: const SignInScreen(),
          );
        }
        final gradients = _gradientForIndex(_index);
        // Otherwise show main app shell
        return Stack(
          children: [
            Container(color: Colors.transparent),
            ...gradients.map(
              (gradient) => Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: gradient),
                ),
              ),
            ),

            Scaffold(
              backgroundColor: Colors.transparent,
              appBar: _index == 0
                  ? MyAppBar(
                      centerTitle: false,
                      title: Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/icon/icon.png',
                              height: 32,
                              width: 32,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'VerdaSense',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        Stack(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.notifications_none_rounded,
                                size: 28,
                                color: Colors.black,
                              ),
                              onPressed: () {},
                            ),
                            Positioned(
                              top: 12,
                              right: 12,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => switchTab(4),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.grey.shade200, width: 1),
                            ),
                            child: const CircleAvatar(
                              radius: 18,
                              backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=47'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                    )
                  : MyAppBar(
                      title: _titleForIndex(_index),
                    ),
              body: IndexedStack(index: _index, children: _tabs),
              bottomNavigationBar: MainBottomNav(
                currentIndex: _index,
                onTap: (i) => setState(() => _index = i),
              ),
            ),
          ],
        );
      },
    );
  }

  String _titleForIndex(int i) {
    switch (i) {
      case 0:
        return 'Home';
      case 1:
        return 'Upload Image';
      case 2:
        return 'Analysis Results';
      case 3:
        return 'Compare Progress';
      case 4:
        return 'Profile';
      default:
        return '';
    }
  }
}

List<Gradient> _gradientForIndex(int i) {
  switch (i) {
    case 0:
      return [AppGradients.topRight, AppGradients.bottomLeft];
    case 1:
      return [AppGradients.topRight, AppGradients.bottomLeft];
    case 2:
      return [AppGradients.topRight];
    case 3:
      return [AppGradients.topRight, AppGradients.bottomLeft];
    case 4:
      return [AppGradients.topRight, AppGradients.bottomLeft];
    default:
      return [AppGradients.topRight, AppGradients.bottomLeft];
  }
}

