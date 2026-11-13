import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/blocs/theme_bloc/theme_bloc.dart';
import 'package:verdasense/main.dart';
import 'package:verdasense/screens/auth/blocs/sign_in_bloc/sign_in_bloc.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/auth/views/sign_in_screen.dart';
import 'package:verdasense/screens/auth/blocs/reset_password_bloc.dart';
import 'package:verdasense/screens/auth/views/reset_password_screen.dart';
import 'package:verdasense/screens/home/views/app_shell.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:verdasense/theme/app_theme.dart';

class MyAppView extends StatelessWidget {
  const MyAppView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, themeState) {
        return MaterialApp(
          title: 'VerdaSense',
          debugShowCheckedModeBanner: false,
          themeMode: themeState.themeMode,
          theme: AppTheme.light(),
          // Light only for now (decision 25): no dark palette exists yet, so
          // ThemeBloc stays wired but dark mode also renders the light theme.
          darkTheme: AppTheme.light(),
      home: BlocListener<AuthenticationBloc, AuthenticationState>(
        listener: (context, state) {
          if (state.status == AuthenticationStatus.authenticated) {
            context.read<AnalysisBloc>().add(const AnalysisStarted());
            context.read<DashboardBloc>().add(const DashboardStarted());
          }
        },
        child: BlocBuilder<AuthenticationBloc, AuthenticationState>(
          builder: (context, state) {
            if (state.status == AuthenticationStatus.authenticated) {
              return const AppShell();
            } else if (state.status == AuthenticationStatus.passwordRecovery) {
              return BlocProvider(
                create: (context) => ResetPasswordBloc(
                  context.read<AuthenticationBloc>().userRepository,
                ),
                child: const ResetPasswordScreen(),
              );
            } else {
              return BlocProvider(
                create: (context) => SignInBloc(
                  context.read<AuthenticationBloc>().userRepository,
                ),
                child: SignInScreen(),
              );
            }
          },
        ),
      ),
          navigatorObservers: [routeObserver],
        );
      },
    );
  }
}