import 'package:flutter/material.dart';

/// Central semantic colour tokens for CivicPulse.
///
/// Every screen and reusable widget reads colours from [AppPalette] instead of
/// hardcoding values. Registering the palette as a [ThemeExtension] means it is
/// available through `context.palette` and animates together with the rest of
/// the Material theme when the user switches modes.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.borderStrong,
    required this.divider,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.error,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.info,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.inputFill,
    required this.disabled,
    required this.disabledText,
    required this.appBarBackground,
    required this.appBarForeground,
    required this.navBackground,
    required this.navIndicator,
    required this.navSelected,
    required this.navUnselected,
    required this.navBorder,
    required this.snackbarBackground,
    required this.snackbarText,
    required this.shadow,
    required this.onSurface,
  });

  final Brightness brightness;

  /// Page background behind scrolling content.
  final Color background;

  /// Default component surface (used by Material widgets).
  final Color surface;

  /// Subtle tinted surface for panels and soft highlights.
  final Color surfaceAlt;

  /// Cards, dialogs, menus and other elevated surfaces.
  final Color surfaceElevated;

  /// Headings, body copy and entered input values.
  final Color textPrimary;

  /// Descriptions, supporting copy and subtitles.
  final Color textSecondary;

  /// Captions, hints and timestamps. Still readable on all surfaces.
  final Color textMuted;

  /// Decorative dividers and low-emphasis card outlines.
  final Color border;

  /// Input outlines, button outlines and other meaningful boundaries.
  final Color borderStrong;

  /// Divider colour.
  final Color divider;

  /// Brand accent used for primary actions and selected states.
  final Color primary;

  /// Text/icons drawn on top of [primary].
  final Color onPrimary;

  /// Soft brand tint used for selected cards and callouts.
  final Color primaryContainer;

  /// Text/icons drawn on top of [primaryContainer].
  final Color onPrimaryContainer;

  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color error;
  final Color errorContainer;
  final Color onErrorContainer;

  final Color info;
  final Color infoContainer;
  final Color onInfoContainer;

  /// Fill used by text fields and dropdowns.
  final Color inputFill;

  /// Fill for disabled controls.
  final Color disabled;

  /// Disabled label/icon colour (kept above 3:1 where practical).
  final Color disabledText;

  final Color appBarBackground;
  final Color appBarForeground;

  final Color navBackground;
  final Color navIndicator;
  final Color navSelected;
  final Color navUnselected;
  final Color navBorder;

  final Color snackbarBackground;
  final Color snackbarText;

  final Color shadow;
  final Color onSurface;

  /// Emerald accent used for positive highlights and hero gradients.
  Color get accent => brightness == Brightness.dark
      ? const Color(0xFF34D399)
      : const Color(0xFF10B981);

  /// Amber used for priority / attention states.
  Color get priority => brightness == Brightness.dark
      ? const Color(0xFFFBBF24)
      : const Color(0xFFF59E0B);

  /// One consistent colour per report status, used by every role so a
  /// status never changes meaning between screens:
  /// Reported/Pending amber, Verified/Under Review blue, Assigned purple,
  /// Accepted/In Progress teal, Submitted for verification orange,
  /// Resolved/Completed green, Rejected red.
  Color statusColor(String status) {
    final dark = brightness == Brightness.dark;
    switch (status.trim().toLowerCase()) {
      case 'reported':
      case 'pending':
        return dark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case 'verified':
      case 'under review':
        return dark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB);
      case 'assigned':
        return dark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED);
      case 'accepted':
      case 'in progress':
        return dark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
      case 'submitted for verification':
        return dark ? const Color(0xFFFDBA74) : const Color(0xFFEA580C);
      case 'resolved':
      case 'completed':
        return dark ? const Color(0xFF6EE7B7) : const Color(0xFF059669);
      case 'rejected':
        return dark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
      default:
        return textMuted;
    }
  }

  /// Light theme: calm civic teal on clean paper-like surfaces.
  static const AppPalette light = AppPalette(
    brightness: Brightness.light,
    onSurface: Color(0xFF122A2E),
    background: Color(0xFFF7FAF9),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE7F3EF),
    surfaceElevated: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF102A26),
    textSecondary: Color(0xFF3E5A54),
    textMuted: Color(0xFF5F7A73),
    border: Color(0xFFD8E7E1),
    borderStrong: Color(0xFF64857C),
    divider: Color(0xFFD8E7E1),
    primary: Color(0xFF0B6B5B),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD3EFE5),
    onPrimaryContainer: Color(0xFF064E41),
    success: Color(0xFF0B7A55),
    successContainer: Color(0xFFD7F2E3),
    onSuccessContainer: Color(0xFF063B22),
    warning: Color(0xFFB45309),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF4A2C00),
    error: Color(0xFFB3261E),
    errorContainer: Color(0xFFFCE4E2),
    onErrorContainer: Color(0xFF601410),
    info: Color(0xFF2563EB),
    infoContainer: Color(0xFFE0E9FF),
    onInfoContainer: Color(0xFF102A66),
    inputFill: Color(0xFFF1F7F4),
    disabled: Color(0xFFE4EAEB),
    disabledText: Color(0xFF6B7F83),
    appBarBackground: Color(0xFF0B6B5B),
    appBarForeground: Color(0xFFFFFFFF),
    navBackground: Color(0xFFFFFFFF),
    navIndicator: Color(0xFFD3EFE5),
    navSelected: Color(0xFF0B6B5B),
    navUnselected: Color(0xFF5F7A73),
    navBorder: Color(0xFFD8E7E1),
    snackbarBackground: Color(0xFF173238),
    snackbarText: Color(0xFFF5F7F8),
    shadow: Color(0x1F0B3D33),
  );

  /// Dark theme: layered slate-teal surfaces with a bright, legible accent.
  static const AppPalette dark = AppPalette(
    brightness: Brightness.dark,
    onSurface: Color(0xFFF1F6F8),
    background: Color(0xFF071512),
    surface: Color(0xFF0F2420),
    surfaceAlt: Color(0xFF16332C),
    surfaceElevated: Color(0xFF122B26),
    textPrimary: Color(0xFFF1F6F8),
    textSecondary: Color(0xFFC2CFD6),
    textMuted: Color(0xFF9FB0B9),
    border: Color(0xFF23473F),
    borderStrong: Color(0xFF4A7D6F),
    divider: Color(0xFF1E3D36),
    primary: Color(0xFF34D399),
    onPrimary: Color(0xFF04231B),
    primaryContainer: Color(0xFF0B3D33),
    onPrimaryContainer: Color(0xFFA7F3D0),
    success: Color(0xFF5FE39A),
    successContainer: Color(0xFF123D2A),
    onSuccessContainer: Color(0xFFB7F5D2),
    warning: Color(0xFFF7C45B),
    warningContainer: Color(0xFF42320E),
    onWarningContainer: Color(0xFFFFE6AE),
    error: Color(0xFFFF8F87),
    errorContainer: Color(0xFF4A1F1E),
    onErrorContainer: Color(0xFFFFD9D5),
    info: Color(0xFF9DBBFF),
    infoContainer: Color(0xFF1B2B52),
    onInfoContainer: Color(0xFFD9E2FF),
    inputFill: Color(0xFF0F2420),
    disabled: Color(0xFF26323A),
    disabledText: Color(0xFF8A9CA6),
    appBarBackground: Color(0xFF0F2420),
    appBarForeground: Color(0xFFF1F6F8),
    navBackground: Color(0xFF0F2420),
    navIndicator: Color(0xFF0B3D33),
    navSelected: Color(0xFF34D399),
    navUnselected: Color(0xFF9FB0B9),
    navBorder: Color(0xFF1E3D36),
    snackbarBackground: Color(0xFFE7EEF2),
    snackbarText: Color(0xFF10272B),
    shadow: Color(0x66000000),
  );

  @override
  AppPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? borderStrong,
    Color? divider,
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? success,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? error,
    Color? errorContainer,
    Color? onErrorContainer,
    Color? info,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? inputFill,
    Color? disabled,
    Color? disabledText,
    Color? appBarBackground,
    Color? appBarForeground,
    Color? navBackground,
    Color? navIndicator,
    Color? navSelected,
    Color? navUnselected,
    Color? navBorder,
    Color? snackbarBackground,
    Color? snackbarText,
    Color? shadow,
    Color? onSurface,
  }) => AppPalette(
    brightness: brightness ?? this.brightness,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceAlt: surfaceAlt ?? this.surfaceAlt,
    surfaceElevated: surfaceElevated ?? this.surfaceElevated,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    border: border ?? this.border,
    borderStrong: borderStrong ?? this.borderStrong,
    divider: divider ?? this.divider,
    primary: primary ?? this.primary,
    onPrimary: onPrimary ?? this.onPrimary,
    primaryContainer: primaryContainer ?? this.primaryContainer,
    onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
    success: success ?? this.success,
    successContainer: successContainer ?? this.successContainer,
    onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
    onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    error: error ?? this.error,
    errorContainer: errorContainer ?? this.errorContainer,
    onErrorContainer: onErrorContainer ?? this.onErrorContainer,
    info: info ?? this.info,
    infoContainer: infoContainer ?? this.infoContainer,
    onInfoContainer: onInfoContainer ?? this.onInfoContainer,
    inputFill: inputFill ?? this.inputFill,
    disabled: disabled ?? this.disabled,
    disabledText: disabledText ?? this.disabledText,
    appBarBackground: appBarBackground ?? this.appBarBackground,
    appBarForeground: appBarForeground ?? this.appBarForeground,
    navBackground: navBackground ?? this.navBackground,
    navIndicator: navIndicator ?? this.navIndicator,
    navSelected: navSelected ?? this.navSelected,
    navUnselected: navUnselected ?? this.navUnselected,
    navBorder: navBorder ?? this.navBorder,
    snackbarBackground: snackbarBackground ?? this.snackbarBackground,
    snackbarText: snackbarText ?? this.snackbarText,
    shadow: shadow ?? this.shadow,
    onSurface: onSurface ?? this.onSurface,
  );

  @override
  AppPalette lerp(covariant AppPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceAlt: mix(surfaceAlt, other.surfaceAlt),
      surfaceElevated: mix(surfaceElevated, other.surfaceElevated),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      border: mix(border, other.border),
      borderStrong: mix(borderStrong, other.borderStrong),
      divider: mix(divider, other.divider),
      primary: mix(primary, other.primary),
      onPrimary: mix(onPrimary, other.onPrimary),
      primaryContainer: mix(primaryContainer, other.primaryContainer),
      onPrimaryContainer: mix(onPrimaryContainer, other.onPrimaryContainer),
      success: mix(success, other.success),
      successContainer: mix(successContainer, other.successContainer),
      onSuccessContainer: mix(onSuccessContainer, other.onSuccessContainer),
      warning: mix(warning, other.warning),
      warningContainer: mix(warningContainer, other.warningContainer),
      onWarningContainer: mix(onWarningContainer, other.onWarningContainer),
      error: mix(error, other.error),
      errorContainer: mix(errorContainer, other.errorContainer),
      onErrorContainer: mix(onErrorContainer, other.onErrorContainer),
      info: mix(info, other.info),
      infoContainer: mix(infoContainer, other.infoContainer),
      onInfoContainer: mix(onInfoContainer, other.onInfoContainer),
      inputFill: mix(inputFill, other.inputFill),
      disabled: mix(disabled, other.disabled),
      disabledText: mix(disabledText, other.disabledText),
      appBarBackground: mix(appBarBackground, other.appBarBackground),
      appBarForeground: mix(appBarForeground, other.appBarForeground),
      navBackground: mix(navBackground, other.navBackground),
      navIndicator: mix(navIndicator, other.navIndicator),
      navSelected: mix(navSelected, other.navSelected),
      navUnselected: mix(navUnselected, other.navUnselected),
      navBorder: mix(navBorder, other.navBorder),
      snackbarBackground: mix(snackbarBackground, other.snackbarBackground),
      snackbarText: mix(snackbarText, other.snackbarText),
      shadow: mix(shadow, other.shadow),
      onSurface: mix(onSurface, other.onSurface),
    );
  }
}

/// Convenient access to the active semantic palette.
extension AppPaletteContext on BuildContext {
  AppPalette get palette {
    final theme = Theme.of(this);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
