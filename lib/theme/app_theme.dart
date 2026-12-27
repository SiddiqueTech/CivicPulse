import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_palette.dart';

/// Builds the two Material 3 themes from the shared [AppPalette] tokens.
///
/// Nothing in the app should need to hardcode a colour: screens can read
/// `context.palette` for semantic values while Material widgets receive their
/// colours from the component themes configured below.
class AppTheme {
  AppTheme._();

  /// Fixed brand colours used by the splash cover, which intentionally keeps
  /// the same deep-navy/royal-blue identity in both modes (Theme 4).
  static const Color splashBackground = Color(0xFF0A2A6B);
  static const Color splashForeground = Color(0xFFF5F8FE);
  static const Color splashMuted = Color(0xFFBFD7F5);

  static ThemeData get light => _build(AppPalette.light);
  static ThemeData get dark => _build(AppPalette.dark);

  static ThemeData _build(AppPalette p) {
    final isDark = p.brightness == Brightness.dark;
    final scheme = _colorScheme(p);
    final textTheme = _textTheme(p);

    final base = ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      fontFamily: 'Roboto',
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      // DropdownButton uses canvasColor for its overlay menu, so keep it on an
      // elevated surface rather than the page background.
      canvasColor: p.surfaceElevated,
      primaryColor: p.primary,
      disabledColor: p.disabledText,
      hintColor: p.textMuted,
      dividerColor: p.divider,
      shadowColor: p.shadow,
      splashColor: p.primary.withValues(alpha: 0.10),
      highlightColor: p.primary.withValues(alpha: 0.06),
      textTheme: textTheme,
      primaryTextTheme: textTheme.apply(
        bodyColor: p.appBarForeground,
        displayColor: p.appBarForeground,
      ),
      extensions: <ThemeExtension<dynamic>>[p],
      iconTheme: IconThemeData(color: p.textSecondary),
      appBarTheme: AppBarTheme(
        backgroundColor: p.appBarBackground,
        foregroundColor: p.appBarForeground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.appBarForeground),
        actionsIconTheme: IconThemeData(color: p.appBarForeground),
        systemOverlayStyle: isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          overflow: TextOverflow.ellipsis,
          color: p.appBarForeground,
          letterSpacing: 0.1,
        ),
        // Hairline under the white (light) / navy (dark) app bar.
        shape: Border(bottom: BorderSide(color: p.divider)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.navBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 76,
        indicatorColor: p.navIndicator,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        shadowColor: p.shadow,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? p.navSelected
                : p.navUnselected,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.navSelected
                : p.navUnselected,
          ),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: p.navBackground,
        selectedItemColor: p.navSelected,
        unselectedItemColor: p.navUnselected,
        selectedLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shadowColor: p.shadow,
        elevation: 1,
        margin: const EdgeInsets.all(4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: p.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.divider, thickness: 1, space: 16),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 14, height: 1.4),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 14),
        floatingLabelStyle: TextStyle(
          color: p.primary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        helperStyle: TextStyle(color: p.textSecondary, fontSize: 12.5),
        errorStyle: TextStyle(color: p.error, fontSize: 12.5),
        counterStyle: TextStyle(color: p.textMuted, fontSize: 12),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        errorMaxLines: 3,
        border: _inputBorder(p.borderStrong),
        enabledBorder: _inputBorder(p.borderStrong),
        focusedBorder: _inputBorder(p.primary, width: 1.6),
        errorBorder: _inputBorder(p.error),
        focusedErrorBorder: _inputBorder(p.error, width: 1.6),
        disabledBorder: _inputBorder(p.border),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.disabledText
                : p.primary,
          ),
          overlayColor: WidgetStatePropertyAll(
            p.primary.withValues(alpha: 0.10),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(48, 44)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? p.disabled : p.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.disabledText
                : p.onPrimary,
          ),
          overlayColor: WidgetStatePropertyAll(
            p.onPrimary.withValues(alpha: 0.12),
          ),
          elevation: const WidgetStatePropertyAll(0),
          shadowColor: WidgetStatePropertyAll(p.shadow),
          minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? p.disabled : p.primary,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.disabledText
                : p.onPrimary,
          ),
          overlayColor: WidgetStatePropertyAll(
            p.onPrimary.withValues(alpha: 0.12),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.disabledText
                : p.primary,
          ),
          overlayColor: WidgetStatePropertyAll(
            p.primary.withValues(alpha: 0.10),
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? p.border
                  : p.borderStrong,
            ),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(48, 52)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
        ),
      ),
      // Deliberately no foreground colour here: IconButtons should inherit the
      // surrounding AppBar/icon colour (navy on the white light-theme app bar,
      // near-white on the navy dark app bar) instead of forcing one colour.
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          overlayColor: WidgetStatePropertyAll(
            p.primary.withValues(alpha: 0.12),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.snackbarBackground,
        contentTextStyle: TextStyle(
          color: p.snackbarText,
          fontSize: 14,
          height: 1.4,
        ),
        // Light snackbar is navy (sky action); dark snackbar is pale (royal).
        actionTextColor: isDark
            ? const Color(0xFF0B4FD6)
            : const Color(0xFF38BDF8),
        behavior: SnackBarBehavior.floating,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: p.shadow,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: TextStyle(
          color: p.textSecondary,
          fontSize: 14.5,
          height: 1.45,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: p.textPrimary, fontSize: 14.5),
        iconColor: p.textSecondary,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(color: p.textPrimary, fontSize: 14.5),
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.surfaceElevated),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: p.border),
            ),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        brightness: p.brightness,
        backgroundColor: p.surfaceAlt,
        selectedColor: p.primary,
        secondarySelectedColor: p.primary,
        disabledColor: p.disabled,
        labelStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          color: p.onPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: p.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        checkmarkColor: p.onPrimary,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textColor: p.textPrimary,
        iconColor: p.textSecondary,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          color: p.textSecondary,
          fontSize: 13,
          height: 1.4,
        ),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: p.surfaceElevated,
        collapsedBackgroundColor: p.surfaceElevated,
        textColor: p.textPrimary,
        collapsedTextColor: p.textPrimary,
        iconColor: p.textSecondary,
        collapsedIconColor: p.textSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.surfaceAlt,
        circularTrackColor: p.surfaceAlt,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.border,
        thumbColor: p.primary,
        overlayColor: p.primary.withValues(alpha: 0.14),
        valueIndicatorColor: p.primary,
        valueIndicatorTextStyle: TextStyle(color: p.onPrimary),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.onPrimary : p.textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? p.primary : p.disabled,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : p.borderStrong,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(p.onPrimary),
        side: BorderSide(color: p.borderStrong, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : p.borderStrong,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.snackbarBackground,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(
          color: p.snackbarText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        waitDuration: const Duration(milliseconds: 350),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primary.withValues(alpha: 0.26),
        selectionHandleColor: p.primary,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(p.textMuted.withValues(alpha: 0.50)),
        radius: const Radius.circular(8),
        thickness: const WidgetStatePropertyAll(6),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        scrimColor: Colors.black.withValues(alpha: 0.45),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.surfaceElevated,
        modalBarrierColor: Colors.black.withValues(alpha: 0.50),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }

  static ColorScheme _colorScheme(AppPalette p) => ColorScheme(
    brightness: p.brightness,
    primary: p.primary,
    onPrimary: p.onPrimary,
    primaryContainer: p.primaryContainer,
    onPrimaryContainer: p.onPrimaryContainer,
    secondary: p.accent,
    onSecondary: p.brightness == Brightness.light
        ? Colors.white
        : const Color(0xFF04263B),
    secondaryContainer: p.primaryContainer,
    onSecondaryContainer: p.onPrimaryContainer,
    tertiary: p.info,
    onTertiary: p.brightness == Brightness.light
        ? Colors.white
        : const Color(0xFF04263B),
    tertiaryContainer: p.infoContainer,
    onTertiaryContainer: p.onInfoContainer,
    error: p.error,
    onError: p.brightness == Brightness.light
        ? Colors.white
        : const Color(0xFF3B0907),
    errorContainer: p.errorContainer,
    onErrorContainer: p.onErrorContainer,
    surface: p.surface,
    onSurface: p.textPrimary,
    surfaceDim: p.brightness == Brightness.dark
        ? const Color(0xFF051026)
        : const Color(0xFFE3EBF8),
    surfaceBright: p.brightness == Brightness.dark
        ? const Color(0xFF16305E)
        : Colors.white,
    surfaceContainerLowest: p.brightness == Brightness.dark
        ? const Color(0xFF051026)
        : Colors.white,
    surfaceContainerLow: p.brightness == Brightness.dark
        ? const Color(0xFF081B3D)
        : const Color(0xFFF8FAFF),
    surfaceContainer: p.brightness == Brightness.dark
        ? const Color(0xFF0A1F44)
        : const Color(0xFFEFF4FC),
    surfaceContainerHigh: p.surfaceElevated,
    surfaceContainerHighest: p.surfaceAlt,
    onSurfaceVariant: p.textSecondary,
    outline: p.borderStrong,
    outlineVariant: p.border,
    shadow: p.shadow,
    scrim: Colors.black,
    inverseSurface: p.snackbarBackground,
    onInverseSurface: p.snackbarText,
    inversePrimary: p.brightness == Brightness.light
        ? const Color(0xFF7FB3FF)
        : const Color(0xFF0B4FD6),
    surfaceTint: Colors.transparent,
  );

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  static TextTheme _textTheme(AppPalette p) {
    final base = ThemeData(
      brightness: p.brightness,
      useMaterial3: true,
      fontFamily: 'Roboto',
    ).textTheme.apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);

    return base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: 52,
        fontWeight: FontWeight.w800,
        height: 1.1,
      ),
      displayMedium: base.displayMedium?.copyWith(
        fontSize: 42,
        fontWeight: FontWeight.w800,
        height: 1.15,
      ),
      displaySmall: base.displaySmall?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        fontSize: 23,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.3,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 16.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        color: p.textPrimary,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14.5,
        height: 1.45,
        color: p.textPrimary,
      ),
      bodySmall: base.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.4,
        color: p.textSecondary,
      ),
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: p.textPrimary,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: p.textSecondary,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: p.textMuted,
      ),
    );
  }
}
