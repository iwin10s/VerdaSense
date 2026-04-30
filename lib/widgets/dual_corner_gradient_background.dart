import 'package:flutter/material.dart';
import 'gradient_circle.dart';

class DualCornerGradientBackground extends StatelessWidget {
  final Widget child;
  final double circleSizeFraction; // fraction of screen width
  final bool topRight;
  final bool bottomLeft;
  final bool topLeft;
  final bool bottomRight;

  const DualCornerGradientBackground({
    super.key,
    required this.child,
    this.circleSizeFraction = 0.6, // default 25% of screen width
    this.topRight = true,
    this.bottomLeft = true,
    this.topLeft = true,
    this.bottomRight = true,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final circleSize = screenWidth * circleSizeFraction;

    return Stack(
      children: [
        Container(color: Colors.white), // base background
        if (topRight)
          GradientCircle(
            size: circleSize,
            alignment: Alignment.topRight,
          ),

        if (bottomLeft)
          GradientCircle(
            size: circleSize,
            alignment: Alignment.bottomLeft,
          ),
          if (topLeft)
          GradientCircle(
            size: circleSize,   
            alignment: Alignment.topLeft,
          ),
          if (bottomRight)
          GradientCircle(
            size: circleSize,
            alignment: Alignment.bottomRight,
          ),    

        child, // actual screen content
      ],
    );
  }
}