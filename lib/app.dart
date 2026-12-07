import 'package:flutter/material.dart';

import 'screens/auth/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/otp_screen.dart';
import 'screens/auth/verification_waiting_screen.dart';
import 'theme/app_theme.dart';
import 'theme/theme_controller.dart';
import 'services/auth_service.dart';

/// Global reference to the auth service (set in main.dart)
final AuthService authService = AuthService.instance;

class CivicPulseApp extends StatelessWidget {
  const CivicPulseApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: ThemeController.mode,
    builder: (context, mode, _) => MaterialApp(
      title: 'CivicPulse',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      themeAnimationDuration: const Duration(milliseconds: 220),
      themeAnimationCurve: Curves.easeOutCubic,
      // Splash screen always appears first on every app start. It then routes
      // appropriately (onboarding / login / verification / role-based home).
      initialRoute: '/home',
      routes: {
        // Email verification screen (unverified users are routed here).
        '/verification': (context) => const VerificationWaitingScreen(),
        // Splash -> routing entry point.
        '/home': (context) => const SplashScreen(),
        '/login': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/otp': (context) => const OtpScreen(
          email: '',
          name: '',
          role: 'Citizen',
        ),
      },
      onGenerateRoute: (settings) {
        // Handle navigation with arguments for login / OTP screens.
        if (settings.name == '/login' && settings.arguments != null) {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (context) => LoginScreen(
              message: args['message'] as String?,
            ),
          );
        }
        if (settings.name == '/otp' && settings.arguments != null) {
          final args = settings.arguments as Map<String, dynamic>;
          return MaterialPageRoute(
            builder: (context) => OtpScreen(
              email: args['email'] as String? ?? '',
              name: args['name'] as String? ?? '',
              role: args['role'] as String? ?? 'Citizen',
              department: args['department'] as String?,
            ),
          );
        }
        return null;
      },
    ),
  );
}
