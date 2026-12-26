import 'package:civic_pulse/screens/auth/login_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_one_screen.dart';
import 'package:civic_pulse/screens/citizen/category_screen.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/screens/settings/settings_screen.dart';
import 'package:civic_pulse/widgets/app_drawer.dart';
import 'package:civic_pulse/widgets/primary_button.dart';
import 'package:civic_pulse/widgets/theme_toggle_button.dart';
import 'package:civic_pulse/widgets/report_step_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Overflow guard: key screens/widgets must lay out cleanly on a narrow
/// 320dp phone with enlarged system text. Any RenderFlex overflow throws
/// during pump and fails these tests.
void main() {
  Future<void> pumpAt320(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pump();
  }

  testWidgets('category grid fits 320dp at 1.3x text', (tester) async {
    await pumpAt320(tester, const CategoryScreen());
    expect(find.text('What would you like to report?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding fits 320dp at 1.3x text', (tester) async {
    await pumpAt320(tester, const OnboardingOneScreen());
    expect(find.text('Next'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login fits 320dp at 1.3x text', (tester) async {
    await pumpAt320(tester, const LoginScreen());
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('step indicator and long button label fit 320dp', (tester) async {
    await pumpAt320(
      tester,
      Scaffold(
        appBar: AppBar(
          title: const Text('Review Report'),
          bottom: const ReportStepIndicator(currentStep: 5),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: PrimaryButton(
            label: 'Review Submitted Verification Evidence',
            icon: Icons.arrow_forward,
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(find.text('5/5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drawer fits 280dp at 1.3x text, settings has one theme button', (
    tester,
  ) async {
    await pumpAt320(
      tester,
      Scaffold(
        body: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 280,
            child: Column(
              children: [
                const CivicDrawerHeader(
                  name: 'Muhammad Siddique With A Very Long Name',
                  email: 'a.very.long.email.address@example.com',
                  subtitle: 'Dept: Roads & Infrastructure Department',
                  role: 'Worker · CivicPulse',
                ),
                const CivicDrawerSectionLabel('Menu'),
                CivicDrawerTile(
                  icon: Icons.category_outlined,
                  label: 'Department Management',
                  selected: true,
                  onTap: () {},
                ),
                CivicDrawerTile(
                  icon: Icons.logout,
                  label: 'Logout',
                  color: Colors.red,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await pumpAt320(tester, const SettingsScreen());
    expect(find.byType(ThemeToggleButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
