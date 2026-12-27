import 'dart:math' as math;

import 'package:civic_pulse/app.dart';
import 'package:civic_pulse/theme/app_palette.dart';
import 'package:civic_pulse/theme/theme_controller.dart';
import 'package:civic_pulse/widgets/theme_toggle_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_test_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initializeTestFirebase);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ThemeController.resetForTesting();
  });

  testWidgets('the one theme toggle switches the whole app immediately', (
    tester,
  ) async {
    await tester.pumpWidget(const CivicPulseApp());
    await pumpFrames(tester);

    expect(find.byType(ThemeToggleButton), findsOneWidget);
    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);

    await tester.tap(find.byTooltip('Switch to dark mode'));
    await pumpFrames(tester);

    expect(ThemeController.mode.value, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.byType(Scaffold).first)).brightness,
      Brightness.dark,
    );
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ThemeController.storageKey), 'dark');

    await tester.tap(find.byTooltip('Switch to light mode'));
    await pumpFrames(tester);

    expect(ThemeController.mode.value, ThemeMode.light);
    expect(find.byTooltip('Switch to dark mode'), findsOneWidget);
    expect(prefs.getString(ThemeController.storageKey), 'light');
  });

  testWidgets('a saved dark preference is restored on launch', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ThemeController.storageKey: 'dark',
    });
    ThemeController.resetForTesting();
    await ThemeController.initialize();

    await tester.pumpWidget(const CivicPulseApp());
    await pumpFrames(tester);

    expect(ThemeController.mode.value, ThemeMode.dark);
    expect(find.byTooltip('Switch to light mode'), findsOneWidget);
  });

  test('both palettes meet WCAG AA for text and meaningful boundaries', () {
    for (final palette in <AppPalette>[AppPalette.light, AppPalette.dark]) {
      final label = palette.brightness.name;

      void textPair(String name, Color foreground, Color background) {
        final ratio = _contrast(foreground, background);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$label $name contrast is ${ratio.toStringAsFixed(2)}:1',
        );
      }

      void uiPair(String name, Color foreground, Color background) {
        final ratio = _contrast(foreground, background);
        expect(
          ratio,
          greaterThanOrEqualTo(3.0),
          reason: '$label $name contrast is ${ratio.toStringAsFixed(2)}:1',
        );
      }

      textPair(
        'textPrimary/background',
        palette.textPrimary,
        palette.background,
      );
      textPair('textPrimary/surface', palette.textPrimary, palette.surface);
      textPair(
        'textPrimary/card',
        palette.textPrimary,
        palette.surfaceElevated,
      );
      textPair('textSecondary/surface', palette.textSecondary, palette.surface);
      textPair('textMuted/surface', palette.textMuted, palette.surface);
      textPair('primary/surface', palette.primary, palette.surface);
      textPair('primary/background', palette.primary, palette.background);
      textPair('onPrimary/primary', palette.onPrimary, palette.primary);
      textPair(
        'onPrimaryContainer/primaryContainer',
        palette.onPrimaryContainer,
        palette.primaryContainer,
      );
      textPair('success/surface', palette.success, palette.surface);
      textPair('warning/surface', palette.warning, palette.surface);
      textPair('error/surface', palette.error, palette.surface);
      textPair('info/surface', palette.info, palette.surface);

      uiPair('borderStrong/surface', palette.borderStrong, palette.surface);
      uiPair(
        'borderStrong/background',
        palette.borderStrong,
        palette.background,
      );
      uiPair('disabledText/surface', palette.disabledText, palette.surface);
      uiPair(
        'navSelected/navBackground',
        palette.navSelected,
        palette.navBackground,
      );
      uiPair(
        'navUnselected/navBackground',
        palette.navUnselected,
        palette.navBackground,
      );
    }
  });
}

/// Pumps frames until the widget tree settles, or until [maxFrames] is hit.
///
/// [WidgetTester.pumpAndSettle] cannot be used here: some screens render a
/// continuously animating progress indicator that never settles, which makes
/// it time out. This bounded equivalent stops as soon as no frame is
/// scheduled, and always stops at [maxFrames].
Future<void> pumpFrames(WidgetTester tester, {int maxFrames = 30}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame) return;
  }
}

double _contrast(Color a, Color b) {
  final l1 = _luminance(a);
  final l2 = _luminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

double _luminance(Color color) {
  double channel(double value) => value <= 0.03928
      ? value / 12.92
      : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}
