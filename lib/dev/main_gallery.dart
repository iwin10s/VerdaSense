import 'package:flutter/material.dart';

import 'package:verdasense/dev/component_gallery_screen.dart';
import 'package:verdasense/theme/app_theme.dart';

/// Separate entry point for the debug component gallery:
///   flutter run -t lib/dev/main_gallery.dart
/// No Supabase, no .env, no BLoCs: just the theme and components.
void main() {
  runApp(
    MaterialApp(
      title: 'Component gallery',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const ComponentGalleryScreen(),
    ),
  );
}
