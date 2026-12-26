import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:firebase_auth/firebase_auth.dart';

import '../../widgets/brand_logo.dart';
import '../../services/auth_service.dart';
import '../../services/local_storage_service.dart';
import 'onboarding_one_screen.dart';
import 'welcome_screen.dart';
import 'verification_waiting_screen.dart';
import 'login_screen.dart';

/// Splash screen shown on every app start.
///
/// Flow:
/// * Splash always appears first.
/// * **Not signed in:** onboarding on first launch (until completed, persisted
///   via [LocalStorageService]); afterwards straight to Login.
/// * **Signed in (email/password), email unverified:** Verification screen.
///   Facebook/Google users skip it - their provider authenticated them.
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

      if (AuthService.userNeedsVerification(refreshed)) {
        // Signed-in email/password user whose email is not verified yet.
        // Facebook/Google users are not gated (see AuthService).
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
    final storage = LocalStorageService.instance;
    if (storage.hasCompletedOnboarding) {
      _navigateToLogin();
      return;
    }
    // First launch: Welcome hero first, then onboarding. If welcome was
    // already seen (app killed during onboarding), go straight to
    // onboarding without replaying it.
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => storage.hasSeenWelcome
            ? const OnboardingOneScreen()
            : const WelcomeScreen(),
      ),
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
    // Fresh Civic splash: deep-teal gradient with a soft emerald glow and a
    // "pulse" line under the brand. Layout is scroll-safe on short screens.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF043F35), Color(0xFF0B6B5B), Color(0xFF10B981)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 24,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
                          const SizedBox(height: 22),
                          const BrandLogo(
                            light: true,
                            iconSize: 22,
                            fontSize: 30,
                          ),
                          const SizedBox(height: 14),
                          // Pulse line: flat, spike, flat - the Civic "Pulse".
                          SizedBox(
                            width: 150,
                            height: 22,
                            child: CustomPaint(painter: _PulseLinePainter()),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Report civic issues. Track progress.\nBuild a better community.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFD7F2E7),
                              fontSize: 14,
                              height: 1.55,
                            ),
                          ),
                          const SizedBox(height: 44),
                          const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a simple ECG-style pulse line in white.
class _PulseLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final midY = size.height / 2;
    final path = Path()
      ..moveTo(0, midY)
      ..lineTo(size.width * 0.34, midY)
      ..lineTo(size.width * 0.44, size.height * 0.08)
      ..lineTo(size.width * 0.54, size.height * 0.92)
      ..lineTo(size.width * 0.62, midY)
      ..lineTo(size.width, midY);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
