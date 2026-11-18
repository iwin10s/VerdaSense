import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:verdasense/app.dart';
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

  Bloc.observer = SimpleBlocObserver();
  runApp(
    MyApp(
      supabaseClient: supabaseClient,
      inferenceBaseUrl: inferenceBaseUrl,
    ),
  );
}
