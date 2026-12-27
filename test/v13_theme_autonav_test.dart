import 'package:civic_pulse/screens/shared/dashboard_return.dart';
import 'package:civic_pulse/theme/app_palette.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Theme 4 royal blue palette', () {
    test('light palette is royal blue on white', () {
      expect(AppPalette.light.primary, const Color(0xFF0B4FD6));
      expect(AppPalette.light.surface, const Color(0xFFFFFFFF));
      expect(AppPalette.light.background, const Color(0xFFF5F8FE));
      expect(AppPalette.light.textPrimary, const Color(0xFF0A1F44));
      expect(AppPalette.light.navSelected, const Color(0xFF0B4FD6));
      // No teal/emerald brand colours remain.
      expect(AppPalette.light.primary, isNot(const Color(0xFF0B6B5B)));
      expect(AppPalette.light.accent, const Color(0xFF0284C7));
    });

    test('dark palette is deep navy variant of same blue family', () {
      expect(AppPalette.dark.background, const Color(0xFF071633));
      expect(AppPalette.dark.surface, const Color(0xFF0A1F44));
      expect(AppPalette.dark.accent, const Color(0xFF38BDF8));
    });

    test('status colours stay semantically clear (mockup chips)', () {
      expect(AppPalette.light.statusColor('Pending'), const Color(0xFF0B4FD6));
      expect(AppPalette.light.statusColor('Resolved'), const Color(0xFF047857));
      expect(
        AppPalette.light.statusColor('In Progress'),
        const Color(0xFFB45309),
      );
      expect(AppPalette.light.statusColor('Rejected'), const Color(0xFFDC2626));
    });

    test('selected filter chip is solid royal blue', () {
      final chip = AppTheme.light.chipTheme;
      expect(chip.selectedColor, const Color(0xFF0B4FD6));
    });
  });

  testWidgets('returnToDashboard pops to root, signals home, shows snackbar', (
    tester,
  ) async {
    final before = dashboardHomeSignal.value;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Dashboard home'),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Builder(
                          builder: (inner) => Scaffold(
                            body: Center(
                              child: ElevatedButton(
                                onPressed: () => returnToDashboard(
                                  inner,
                                  message: 'Report submitted successfully.',
                                ),
                                child: const Text('Submit'),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Open form'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    expect(find.text('Submit'), findsOneWidget);

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    // Back on dashboard root, form gone, success snackbar visible.
    expect(find.text('Dashboard home'), findsOneWidget);
    expect(find.text('Submit'), findsNothing);
    expect(find.text('Report submitted successfully.'), findsOneWidget);
    expect(dashboardHomeSignal.value, before + 1);
    // No intermediate View buttons anywhere in this flow.
    expect(find.text('View My Reports'), findsNothing);
    expect(find.text('View Report'), findsNothing);
  });
}
