import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';

import 'package:civic_pulse/theme/app_palette.dart';

class VerificationWaitingScreen extends StatefulWidget {
  const VerificationWaitingScreen({super.key});

  @override
  State<VerificationWaitingScreen> createState() =>
      _VerificationWaitingScreenState();
}

class _VerificationWaitingScreenState extends State<VerificationWaitingScreen>
    with WidgetsBindingObserver {
  bool _isChecking = false;
  bool _isResending = false;
  bool _hasNavigated = false;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    // Check verification status only.
    // DO NOT send verification email automatically here.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _checkVerificationStatus();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkVerificationStatus();
    }
  }

  // Reload Firebase user and check email verification.
  Future<void> _checkVerificationStatus() async {
    if (_isChecking || _hasNavigated) return;

    final user = _auth.currentUser;

    if (user == null) return;

    if (mounted) {
      setState(() => _isChecking = true);
    }

    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      debugPrint('Verification check error: ${e.code}');
    } catch (e) {
      debugPrint('Unexpected verification check error: $e');
    }

    if (!mounted) return;

    final refreshed = _auth.currentUser;
    // Social (Facebook/Google) users never belong on this screen; if one
    // lands here (e.g. an older build routed them), let them through.
    final verified =
        refreshed != null && !AuthService.userNeedsVerification(refreshed);

    setState(() => _isChecking = false);

    if (verified && refreshed != null && !_hasNavigated) {
      _hasNavigated = true;

      try {
        await AuthService.instance.syncEmailVerified(true);

        if (!mounted) return;

        _message('Your email has been verified. Welcome to CivicPulse!');

        await AuthService.instance.navigateAfterAuth(context);
      } catch (e) {
        _hasNavigated = false;

        if (mounted) {
          _message(
            'Email verified, but dashboard navigation failed. Please try again.',
          );
        }

        debugPrint('Post-verification navigation error: $e');
      }
    }
  }

  // Email is sent ONLY when the user clicks Resend.
  Future<void> _resendVerificationEmail() async {
    if (_isResending) return;

    final user = _auth.currentUser;

    if (user == null) {
      _message('No account found. Please log in again.');
      return;
    }

    if (user.emailVerified) {
      _message('Your email is already verified.');
      await _checkVerificationStatus();
      return;
    }

    setState(() => _isResending = true);

    try {
      await user.sendEmailVerification();

      if (!mounted) return;

      _message('A new verification link has been sent to ${user.email}.');
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _message('Could not resend verification email: ${e.message ?? e.code}.');
    } catch (e) {
      if (!mounted) return;

      _message('Could not resend verification email. Check your connection.');
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors =
        Theme.of(context).extension<AppPalette>() ?? AppPalette.light;

    final textTheme = Theme.of(context).textTheme;
    final email = _auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const BrandMark(size: 80),

                const SizedBox(height: 32),

                Text(
                  'Check Your Email',
                  style: textTheme.headlineMedium?.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 16),

                Text(
                  email.isNotEmpty
                      ? 'Please verify $email to continue. If you do not '
                            'see the verification email, tap Resend below.'
                      : 'Please verify your email to continue. If you do '
                            'not see the verification email, tap Resend below.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 8),

                Text(
                  'Please check your inbox and click the verification link.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                if (_isChecking)
                  const CircularProgressIndicator()
                else
                  const SizedBox(height: 4),

                const SizedBox(height: 24),

                Text(
                  'Once verified, you will be taken to your dashboard automatically.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 24),

                PrimaryButton(
                  label: _isChecking
                      ? 'Checking...'
                      : 'Refresh / Check Verification Status',
                  icon: Icons.refresh,
                  onPressed: _isChecking
                      ? null
                      : () => _checkVerificationStatus(),
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: _isResending
                        ? null
                        : () => _resendVerificationEmail(),
                    icon: const Icon(Icons.email_outlined),
                    label: Text(
                      _isResending ? 'Sending...' : 'Resend Verification Email',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
