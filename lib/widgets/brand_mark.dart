import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

class BrandMark extends StatelessWidget {
  final double size;

  const BrandMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: BoxShape.circle,
        border: Border.all(color: colors.border, width: 1),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.location_on_rounded,
        color: colors.primary,
        size: size * 0.55,
      ),
    );
  }
}
