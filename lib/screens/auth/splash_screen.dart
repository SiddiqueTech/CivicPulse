import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../../widgets/brand_logo.dart';
import '../../services/auth_service.dart';
import '../../services/local_storage_service.dart';
import 'onboarding_one_screen.dart';
import 'verification_waiting_screen.dart';
import 'login_screen.dart';

/// Splash screen shown on every app start.
///
/// Flow:
/// * Splash always appears first.
/// * **Not signed in:** onboarding on first launch (until completed, persisted
///   via [LocalStorageService]); afterwards straight to Login.
/// * **Signed in, email unverified:** Email Verification screen.
/// * **Signed in + verified:** Firestore profile retrieved; role-based routing
///   (Citizen / Admin / Worker pending / Worker approved). Missing or invalid
///   profile is handled safely - never an incorrect dashboard.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  /// Guard against duplicate navigation.
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _scheduleRoute();
  }

  void _scheduleRoute() {
    // Brief splash, then route. Post-frame + mounted checks prevent
    // navigation during build and after dispose.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      await _route();
    });
  }

  Future<void> _route() async {
    if (_hasNavigated) return;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        // Not authenticated.
        _hasNavigated = true;
        _enterApp();
        return;
      }

      // Refresh Firebase user information; never assume it is up to date.
      try {
        await user.reload();
      } catch (_) {
        // Transient failure - fall back to cached user.
      }
      final refreshed = FirebaseAuth.instance.currentUser ?? user;
      if (!mounted) return;

      if (!refreshed.emailVerified) {
        // Signed in but email not verified - cannot access dashboards.
        _hasNavigated = true;
        _navigateToVerification();
        return;
      }

      // Verified: shared role-based router reads the Firestore profile.
      _hasNavigated = true;
      await AuthService.instance.navigateAfterAuth(context);
    } catch (_) {
      // Never leave the splash spinning forever; route safely.
      if (!mounted) return;
      _hasNavigated = true;
      _navigateToLogin();
    }
  }

  /// Enters the signed-out app.
  ///
  /// First-time users get the full onboarding sequence
  /// (One -> Two -> Three -> Login); a returning user who already completed it
  /// goes straight to Login so onboarding is never replayed.
  void _enterApp() {
    if (!mounted) return;
    if (LocalStorageService.instance.hasCompletedOnboarding) {
      _navigateToLogin();
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const OnboardingOneScreen()),
      (route) => false,
    );
  }

  /// Navigate to login screen
  void _navigateToLogin() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  /// Navigate to verification waiting screen
  void _navigateToVerification() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const VerificationWaitingScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const BrandLogo(light: true, iconSize: 20, fontSize: 19),
                const SizedBox(height: 18),
                const Text(
                  'Report local issues. Track progress.\nBuild a better community.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 13.5,
                    height: 1.55,
                  ),
                ),
                const Spacer(),
                const CircularProgressIndicator(),
                const SizedBox(height: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
