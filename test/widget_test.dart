import 'package:civic_pulse/app.dart';
import 'package:civic_pulse/screens/auth/login_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_one_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_three_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_two_screen.dart';
import 'package:civic_pulse/screens/auth/splash_screen.dart';
import 'package:civic_pulse/screens/auth/verification_waiting_screen.dart';
import 'package:civic_pulse/screens/auth/welcome_screen.dart';
import 'package:civic_pulse/services/local_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_test_setup.dart';

/// Pumps frames until the tree settles, or until [maxFrames] is reached.
///
/// `pumpAndSettle` cannot be used here: SplashScreen renders an indeterminate
/// `CircularProgressIndicator` that never settles, which makes it time out.
Future<void> pumpFrames(WidgetTester tester, {int maxFrames = 30}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame) return;
  }
}

void main() {
  setUpAll(initializeTestFirebase);

  testWidgets(
    'unauthenticated startup opens SplashScreen, never Check Your Email',
    (WidgetTester tester) async {
      // Fresh install: no onboarding flag stored.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalStorageService.instance.init();

      await tester.pumpWidget(const CivicPulseApp());

      // AuthService.shouldShowVerificationScreen is false when there is no
      // signed-in user, so lib/app.dart selects '/home' -> SplashScreen.
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(VerificationWaitingScreen), findsNothing);
      expect(find.text('Check Your Email'), findsNothing);

      // Drain SplashScreen's 800 ms auto-navigation so no timer is left
      // pending, and confirm verification was never opened.
      await pumpFrames(tester);
      expect(find.byType(VerificationWaitingScreen), findsNothing);
      expect(find.text('Check Your Email'), findsNothing);
    },
  );

  testWidgets('first launch shows Welcome, then onboarding', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LocalStorageService.instance.init();

    await tester.pumpWidget(const CivicPulseApp());
    expect(find.byType(SplashScreen), findsOneWidget);

    // SplashScreen auto-navigates after 800 ms to the Welcome screen.
    await pumpFrames(tester);
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(LocalStorageService.instance.hasSeenWelcome, isFalse);

    await tester.tap(find.text('Get Started'));
    await pumpFrames(tester);

    expect(LocalStorageService.instance.hasSeenWelcome, isTrue);
    expect(find.byType(OnboardingOneScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(VerificationWaitingScreen), findsNothing);
  });

  testWidgets('returning user skips onboarding and opens LoginScreen', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'civic_pulse_onboarding_completed': true,
    });
    await LocalStorageService.instance.init();

    await tester.pumpWidget(const CivicPulseApp());
    await pumpFrames(tester);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(OnboardingOneScreen), findsNothing);
    expect(find.byType(VerificationWaitingScreen), findsNothing);
  });

  testWidgets(
    'onboarding runs One -> Two -> Three -> Login and marks completion',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalStorageService.instance.init();

      await tester.pumpWidget(const CivicPulseApp());
      await pumpFrames(tester);
      expect(find.byType(WelcomeScreen), findsOneWidget);
      await tester.tap(find.text('Get Started'));
      await pumpFrames(tester);
      expect(find.byType(OnboardingOneScreen), findsOneWidget);
      expect(LocalStorageService.instance.hasCompletedOnboarding, isFalse);

      await tester.tap(find.text('Next'));
      await pumpFrames(tester);
      expect(find.byType(OnboardingTwoScreen), findsOneWidget);

      await tester.tap(find.text('Next'));
      await pumpFrames(tester);
      expect(find.byType(OnboardingThreeScreen), findsOneWidget);

      // Still incomplete until the final screen is dismissed.
      expect(LocalStorageService.instance.hasCompletedOnboarding, isFalse);

      await tester.tap(find.text('Get started'));
      await pumpFrames(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(LocalStorageService.instance.hasCompletedOnboarding, isTrue);
      expect(find.byType(VerificationWaitingScreen), findsNothing);
    },
  );
}
