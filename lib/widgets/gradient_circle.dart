import 'package:flutter/material.dart';

class GradientCircle extends StatelessWidget {
  final double size;
  final Alignment alignment;

  const GradientCircle({
    super.key,
    required this.size,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [Color.fromRGBO(165, 227, 255, 1), Colors.white],
            stops: [0.0, 1.0],
          ),
        ),
      ),
    );
  }
}
