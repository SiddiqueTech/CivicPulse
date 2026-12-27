import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';

/// The single app-wide theme toggle.
///
/// In Light Mode it shows a moon and offers "Switch to dark mode"; in Dark Mode
/// it shows a sun and offers "Switch to light mode". It is used in the shared
/// app bar of every screen, so there is never a separate Light button and Dark
/// button (and no theme-selection screen or dialog).
class ThemeToggleButton extends StatelessWidget {
  /// Set when the button sits on the fixed royal-blue splash cover.
  final bool onBrand;

  const ThemeToggleButton({super.key, this.onBrand = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        final isDark = mode == ThemeMode.dark;
        final actionLabel = isDark
            ? 'Switch to light mode'
            : 'Switch to dark mode';

        return IconButton(
          tooltip: actionLabel,
          onPressed: () => ThemeController.toggle(),
          style: onBrand
              ? IconButton.styleFrom(
                  foregroundColor: AppTheme.splashForeground,
                  hoverColor: Colors.white.withValues(alpha: 0.12),
                  highlightColor: Colors.white.withValues(alpha: 0.18),
                )
              : null,
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.75, end: 1).animate(animation),
                child: child,
              ),
            ),
            child: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              key: ValueKey<bool>(isDark),
              semanticLabel: actionLabel,
            ),
          ),
        );
      },
    );
  }
}
