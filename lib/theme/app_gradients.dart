import 'package:flutter/material.dart';

class AppGradients {
  // Linear gradients for full-screen transitions (if needed)
  static const topRight = RadialGradient(
    center: Alignment(0.9, -0.7), // Top Right
    radius: 1.2, // Increased radius for a softer spread
    colors: [
      Color.fromRGBO(165, 227, 255, 1),
      Color.fromRGBO(255, 255, 255, 1), // Fully transparent white
    ],
    stops: [0.0, 1.0],
  );

  static const topLeft = RadialGradient(
    center: Alignment(0.9, 0.8),
    radius: 1.2,
    colors: [
      Color.fromRGBO(165, 227, 255, 1),
      Color.fromRGBO(255, 255, 255, 0), // Fully transparent white
    ],
    stops: [0.0, 1.0],
  );

  static const bottomLeft = RadialGradient(
    center: Alignment(-0.8, 0.9), // Bottom Left
    radius: 1.2,
    colors: [
      Color.fromRGBO(165, 227, 255, 1),
      Color.fromRGBO(255, 255, 255, 0), // Fully transparent white
    ],
    stops: [0.0, 1.0],
  );

  static const bottomRight = RadialGradient(
    center: Alignment(0.9, 0.9), // Bottom Right
    radius: 1.2,
    colors: [
      Color.fromRGBO(165, 227, 255, 1),
      Color.fromRGBO(255, 255, 255, 0), // Fully transparent white
    ],
    stops: [0.0, 1.0],
  );

  static const upload = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFB8F2E6), Color(0xFFB8F2E6CC), Color(0xFFB8F2E6B8)],
  );

  static const analysis = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFC3AED6), Color(0xFFC3AED6CC), Color(0xFFC3AED6B8)],
  );

  static const comparison = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFD6A5), Color(0xFFFFD6A5CC), Color(0xFFFFD6A5B8)],
  );

  // Radial gradient for dual-corner glow
  static const radialCorner = RadialGradient(
    center: Alignment.center,
    radius: 0.8,
    colors: [Color.fromRGBO(165, 227, 255, 1), Colors.white],
    stops: [0.0, 1.0],
  );
}
