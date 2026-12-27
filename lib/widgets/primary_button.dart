import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool onBrand;
  final IconData? icon;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.onBrand = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    // On the fixed royal-blue splash cover the button must stay white. Every
    // other screen uses the theme-aware primary action colour.
    final background = onBrand ? colors.surface : colors.primary;
    final foreground = onBrand ? colors.primary : colors.onPrimary;
    final side = onBrand ? BorderSide(color: colors.border) : BorderSide.none;

    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: colors.disabled,
          disabledForegroundColor: colors.disabledText,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: side,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}
