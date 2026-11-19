import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:user_repository/user_repository.dart';
import 'package:verdasense/app_view.dart';
import 'package:verdasense/blocs/authentication_bloc/authentication_bloc.dart';
import 'package:verdasense/blocs/authentication_bloc/clear_cached_images.dart';
import 'package:verdasense/blocs/theme_bloc/theme_bloc.dart';
import 'package:verdasense/screens/analysis/blocs/analysis_bloc.dart';
import 'package:verdasense/screens/dashboard/blocs/dashboard_bloc.dart';
import 'package:wound_repository/wound_repository.dart';
import 'package:appointment_repository/appointment_repository.dart';

class MyApp extends StatelessWidget {

  final SupabaseClient supabaseClient;
  final String inferenceBaseUrl;

  /// Unified CV API client (VERDASENSE_CV_API_BASE_URL); null = legacy flow.
  final CvAnalysisClient? cvClient;

  /// Research retrieval client (VERDASENSE_RETRIEVAL_API_BASE_URL); null = no evidence preview.
  final EvidenceClient? evidenceClient;

  /// Dressing recommendation client (same base URL); null = no recommendation button.
  final RecommendationClient? recommendationClient;

  const MyApp({
    super.key,
    required this.supabaseClient,
    required this.inferenceBaseUrl,
    this.cvClient,
    this.evidenceClient,
    this.recommendationClient,
  });

  @override
  Widget build(BuildContext context) {

    // Initialize repositories with same Supabase client
    final userRepository = SupabaseUsersRepo(supabaseClient);
    final woundsRepository = SupabaseWoundsRepo(
      supabaseClient,
      baseUrl: inferenceBaseUrl,
    );
    final appointmentRepository = SupabaseAppointmentRepo(supabaseClient);

    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<UserRepository>.value(value: userRepository),
        RepositoryProvider<WoundRepository>.value(value: woundsRepository),
        RepositoryProvider<AppointmentRepository>.value(value: appointmentRepository),
        if (cvClient != null) RepositoryProvider<CvAnalysisClient>.value(value: cvClient!),
        if (evidenceClient != null) RepositoryProvider<EvidenceClient>.value(value: evidenceClient!),
        if (recommendationClient != null) RepositoryProvider<RecommendationClient>.value(value: recommendationClient!),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthenticationBloc>(
            create: (context) => AuthenticationBloc(
              userRepository: userRepository,
              onSignedOut: clearCachedImages,
            ),
          ),
          BlocProvider<ThemeBloc>(
            create: (context) => ThemeBloc(),
          ),
          BlocProvider<AnalysisBloc>(
            create: (context) => AnalysisBloc(
              woundRepository: context.read<WoundRepository>(),
            ),
          ),
          BlocProvider<DashboardBloc>(
            create: (context) => DashboardBloc(
              woundRepository: context.read<WoundRepository>(),
            ),
          ),
        ],
        child: const MyAppView(),
      ),
    );
  }
}