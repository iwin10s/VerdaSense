import 'dart:io' show HttpClient;

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:verdasense/app.dart';
import 'package:http/io_client.dart';
import 'package:wound_repository/wound_repository.dart' show CvAnalysisClient, EvidenceClient, RecommendationClient;
import 'package:verdasense/diagnostics/perf_log.dart';
import 'package:verdasense/simple_bloc_observer.dart';

final RouteObserver<PageRoute> routeObserver = RouteObserver<PageRoute>();

/// Portrait only on phones (shortest side under 600 logical px), because
/// Mark's boxes assume one screen size (decision AV). Tablets aren't locked;
/// Android 16 ignores the lock on large screens anyway, so Mark also clears
/// its boxes when the size changes.
Future<void> lockPortraitOnPhones() async {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return;
  final view = views.first;
  final shortest = view.physicalSize.shortestSide / view.devicePixelRatio;
  if (shortest >= 600) return;
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
}

/// The signed-in user's Supabase access token for the CV API, refreshing an
/// expired session first. Null when signed out or the refresh fails. The
/// token is never logged.
Future<String?> currentAccessToken(SupabaseClient client) async {
  var session = client.auth.currentSession;
  if (session == null) return null;
  if (session.isExpired) {
    try {
      session = (await client.auth.refreshSession()).session;
    } catch (_) {
      return null;
    }
  }
  return session?.accessToken;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await lockPortraitOnPhones();
  PerfLog.install(); // Temporary, debug only (release checklist → Performance).

  // Inter font licence (SIL OFL 1.1), shown on Flutter's licence page.
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Inter'], license);
  });

  // Load environment variables
  await dotenv.load(fileName: ".env");

  // Read inference backend base URL (for wound segmentation server)
  // Fallback to the current default if not provided.
  final inferenceBaseUrl =
      dotenv.env["WOUND_SEGMENTATION_BASE_URL"] ?? "https://wingteng-woundsegmenter.hf.space";
  
  // Initialize Supabase
  await Supabase.initialize(
    url: dotenv.env["SUPABASE_URL"]!,
    anonKey: dotenv.env["SUPABASE_KEY"]!,
  ); 

  // Initialize Supabase client
  final supabaseClient = Supabase.instance.client;

  // Unified VerdaSense CV API (verdasense.cv.v1): YOLO first, then the
  // confirmed box. Separate from WOUND_SEGMENTATION_BASE_URL (legacy Space).
  // Local emulator development: http://10.0.2.2:8010 (debug builds only).
  final cvBase = dotenv.env['VERDASENSE_CV_API_BASE_URL']?.trim();
  final cvClient = (cvBase == null || cvBase.isEmpty)
      ? null
      : CvAnalysisClient(
          baseUrl: Uri.parse(cvBase),
          accessToken: () => currentAccessToken(supabaseClient),
          // Fail fast when the backend isn't reachable (measured ~50 s on the
          // emulator without it); analysis itself keeps the 3-minute limit.
          httpClient: IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10)),
        );

  // Research retrieval API (verdasense.retrieval.v1): supporting-evidence
  // citations for a saved assessment. Unset = no evidence preview.
  final retrievalBase = dotenv.env['VERDASENSE_RETRIEVAL_API_BASE_URL']?.trim();
  final evidenceClient = (retrievalBase == null || retrievalBase.isEmpty)
      ? null
      : EvidenceClient(
          baseUrl: Uri.parse(retrievalBase),
          accessToken: () => currentAccessToken(supabaseClient),
          httpClient: IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10)),
        );

  // Dressing recommendation API (verdasense.recommendation.v1) on the same
  // backend. The backend owns rules, retrieval, model and prompt.
  final recommendationClient = (retrievalBase == null || retrievalBase.isEmpty)
      ? null
      : RecommendationClient(
          baseUrl: Uri.parse(retrievalBase),
          accessToken: () => currentAccessToken(supabaseClient),
          httpClient: IOClient(HttpClient()..connectionTimeout = const Duration(seconds: 10)),
        );

  Bloc.observer = SimpleBlocObserver();
  runApp(
    MyApp(
      supabaseClient: supabaseClient,
      inferenceBaseUrl: inferenceBaseUrl,
      cvClient: cvClient,
      evidenceClient: evidenceClient,
      recommendationClient: recommendationClient,
    ),
  );
}
