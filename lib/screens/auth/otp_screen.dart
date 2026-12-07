import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'login_screen.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String name;
  final String role;
  final String? department;

  /// Firebase Auth instance for checking email verification status.
  ///
  /// Tests may inject a mock here. When null, [FirebaseAuth.instance] is
  /// resolved lazily on first use, so constructing this widget does not
  /// require Firebase to have been initialized.
  final FirebaseAuth? firebaseAuth;

  const OtpScreen({
    super.key,
    required this.email,
    required this.name,
    this.role = 'Citizen',
    this.department,
    this.firebaseAuth,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> with WidgetsBindingObserver {
  /// Lazily resolved fallback to the default Firebase instance.
  FirebaseAuth? _defaultFirebaseAuth;

  /// Prevents repeated navigation.
  bool _hasNavigated = false;

  /// Prevents concurrent reload checks.
  bool _isChecking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Re-check verification when the app resumes (user returns from email app).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkVerificationStatusAfterReload();
    }
  }

  /// The Firebase Auth instance this screen uses: a mock injected through
  /// [OtpScreen.firebaseAuth] when provided, otherwise the default
  /// [FirebaseAuth.instance], resolved on first use.
  FirebaseAuth get _auth =>
      widget.firebaseAuth ??
      (_defaultFirebaseAuth ??= FirebaseAuth.instance);

  /// Checks whether the current Firebase user's email is verified.
  bool _checkEmailVerificationStatus() {
    final firebaseAuth = _auth;
    final User? firebaseUser = firebaseAuth.currentUser;

    if (firebaseUser != null) {
      return firebaseUser.emailVerified;
    }

    // No Firebase user - unverified
    return false;
  }

  /// Resends the email verification link via Firebase Auth.
  Future<void> _resendVerificationEmail() async {
    final firebaseAuth = _auth;
    final User? firebaseUser = firebaseAuth.currentUser;

    if (firebaseUser != null && !firebaseUser.emailVerified) {
      try {
        await firebaseUser.sendEmailVerification();

        if (!mounted) return;

        _message(
          'A new verification link has been sent to ${firebaseUser.email}.',
        );
      } on FirebaseAuthException catch (e) {
        if (!mounted) return;
        _message('Failed to resend verification link: ${e.message}');
      }
    } else if (firebaseUser != null && firebaseUser.emailVerified) {
      _message('Your email is already verified.');
    } else {
      _message(
        'No Firebase account found. Email verification link cannot be resent '
            'from this screen. Please use the login screen.',
      );
    }
  }

  /// Checks verification status after reloading the Firebase user.
  Future<void> _checkVerificationStatusAfterReload() async {
    if (_isChecking || _hasNavigated) return;
    _isChecking = true;
    final firebaseAuth = _auth;
    final User? firebaseUser = firebaseAuth.currentUser;

    try {
      if (firebaseUser != null) {
        try {
          await firebaseUser.reload();

          if (!mounted) return;

          final refreshedUser = firebaseAuth.currentUser;

          if (refreshedUser != null && refreshedUser.emailVerified) {
            _hasNavigated = true;
            _message('Your email has been verified. Welcome to CivicPulse!');
            await _navigateAfterVerification();
          } else {
            _message(
              'Your email is not yet verified. Please check your inbox and '
                  'click the verification link.',
            );
          }
        } on FirebaseAuthException catch (e) {
          if (!mounted) return;
          _message('Failed to refresh verification status: ${e.message}');
        }
      } else {
        _hasNavigated = true;
        await _navigateAfterVerification();
      }
    } finally {
      _isChecking = false;
    }
  }

  /// Navigates to the appropriate destination after email verification.
  ///
  /// The authoritative role comes from the Firestore profile - NOT from the
  /// `role` passed into this screen. A signed-in user can never self-assign
  /// Admin, and an unverified user can never reach a dashboard. Uses the shared
  /// [AuthService.navigateAfterAuth] router (no duplicate navigation).
  Future<void> _navigateAfterVerification() async {
    final firebaseUser = _auth.currentUser;

    if (firebaseUser == null) {
      // No Firebase user - go to login
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      return;
    }

    if (!firebaseUser.emailVerified) {
      // Should not happen if called after verification, but handle gracefully.
      return;
    }

    if (!mounted) return;
    await AuthService.instance.syncEmailVerified(true);
    await AuthService.instance.navigateAfterAuth(context);
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    final isEmailVerified = _checkEmailVerificationStatus();
    final User? currentUser = _auth.currentUser;

    Widget buildStatusText() {
      if (currentUser != null && !isEmailVerified) {
        return Text(
          'A verification link has been sent to ${widget.email}.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
            height: 1.5,
          ),
        );
      } else if (currentUser != null && isEmailVerified) {
        return Text(
          'Your email has been verified. Welcome to CivicPulse!',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: Colors.green,
            fontWeight: FontWeight.w700,
          ),
        );
      } else {
        return Text(
          'Account not recognized. Please log in.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
            height: 1.5,
          ),
        );
      }
    }

    /// No action buttons are shown - the app automatically handles
    /// verification detection on app resume via WidgetsBindingObserver
    /// and navigates to the appropriate dashboard.

    return Scaffold(
      appBar: AppBar(
        actions: const [ThemeToggleButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          children: [
            const Center(
              child: BrandMark(size: 66),
            ),
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.mark_email_read_outlined,
                  size: 38,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Verify Your Email',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 12),
            buildStatusText(),
            const SizedBox(height: 28),
            // No action buttons - automatic verification detection only
            // The user will be redirected to their dashboard when
            // email verification is detected (on app resume or login)
            const SizedBox(height: 12),
            // Simplified: just show that we're waiting for verification
            // and will auto-navigate when complete
            Text(
              'Waiting for email verification...',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            // Refresh / Check Verification Status
            PrimaryButton(
              label: 'Refresh / Check Verification Status',
              icon: Icons.refresh,
              onPressed: _checkVerificationStatusAfterReload,
            ),
            const SizedBox(height: 10),
            // Resend Verification Email
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _resendVerificationEmail,
                icon: const Icon(Icons.email_outlined),
                label: const Text(
                  'Resend Verification Email',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LoginScreen(),
                  ),
                      (route) => false,
                );
              },
              child: const Text('Switch Account'),
            ),
          ],
        ),
      ),
    );
  }
}