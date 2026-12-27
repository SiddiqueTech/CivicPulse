import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

class BrandLogo extends StatelessWidget {
  final double iconSize;
  final double fontSize;

  /// Used only on the fixed royal-blue splash cover.
  final bool light;

  const BrandLogo({
    super.key,
    this.iconSize = 20,
    this.fontSize = 18,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = light ? Colors.white : palette.textPrimary;
    // Royal-blue pin beside the navy wordmark (white on the splash cover).
    final iconColor = light ? Colors.white : palette.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on_outlined, color: iconColor, size: iconSize),
        const SizedBox(width: 6),
        Text(
          'CivicPulse',
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}
