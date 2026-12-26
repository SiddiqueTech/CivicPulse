import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../auth/signup_screen.dart';
import 'password_screens.dart';
import '../../services/auth_service.dart';
import '../../services/social_auth_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.message});

  /// Optional message to surface once the screen is shown (e.g. missing
  /// profile recovery notice).
  final String? message;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool hidePassword = true;

  /// Prevents duplicate submissions / duplicate navigation.
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final message = widget.message;
    if (message != null && message.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _message(message);
      });
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (_isSubmitting) return;

    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      _message('Please enter your email and password.');
      return;
    }
    if (!_isValidEmail(email)) {
      _message('Please enter a valid email address.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Firebase email/password login. Persistent sessions are handled by
      // Firebase Auth; the restored session is re-read on app restart.
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      // Shared router: reloads user, re-checks email verification, reads the
      // Firestore profile, and navigates to exactly one destination.
      await AuthService.instance.navigateAfterAuth(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _message(_authErrorMessage(e));
    } on Exception {
      if (!mounted) return;
      _message(
        'Something went wrong. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final userCred = await SocialAuthService.instance.signInWithGoogle();

      if (!mounted) return;

      if (userCred == null || userCred.user == null) {
        setState(() => _isSubmitting = false);
        return;
      }

      await SocialAuthService.instance.handleSocialAuthSuccess(
        context: context,
        user: userCred.user!,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _message(SocialAuthService.instance.mapAuthErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      final detail = e.toString().replaceFirst('Exception: ', '').trim();
      _message(
        detail.isNotEmpty
            ? detail
            : 'Google sign-in failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleFacebookSignIn() async {
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final userCred = await SocialAuthService.instance.signInWithFacebook();

      if (!mounted) return;

      if (userCred == null || userCred.user == null) {
        setState(() => _isSubmitting = false);
        return;
      }

      await SocialAuthService.instance.handleSocialAuthSuccess(
        context: context,
        user: userCred.user!,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _message(SocialAuthService.instance.mapAuthErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      final detail = e.toString().replaceFirst('Exception: ', '').trim();
      _message(
        detail.isNotEmpty
            ? detail
            : 'Facebook login failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  bool _isValidEmail(String email) {
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return regex.hasMatch(email);
  }

  /// Map Firebase Auth error codes to understandable messages.
  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Incorrect email or password. Please try again.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      case 'user-token-expired':
      case 'session-expired':
        return 'Your session has expired. Please sign in again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled. Contact support.';
      default:
        return 'Sign-in failed: ${e.message ?? e.code}. Please try again.';
    }
  }

  // Message helper.
  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            const Align(
              alignment: Alignment.centerRight,
              child: ThemeToggleButton(),
            ),
            const SizedBox(height: 8),
            const Center(child: BrandMark(size: 70)),
            const SizedBox(height: 14),
            Text(
              'Welcome Back',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Sign in to continue to CivicPulse',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Email address',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                hintText: 'Enter your email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Password',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                hintText: 'Enter your password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ForgotPasswordScreen(
                      initialEmail: emailController.text.trim(),
                    ),
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(48, 44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Forgot Password?',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: _isSubmitting ? 'Signing in...' : 'Sign In',
              onPressed: _isSubmitting ? null : _handleSignIn,
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'or continue with',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _handleGoogleSignIn,
              icon: const Icon(Icons.g_mobiledata, size: 26),
              label: const Text('Google'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _handleFacebookSignIn,
              icon: const Icon(Icons.facebook, size: 22),
              label: const Text('Facebook'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                minimumSize: const Size.fromHeight(52),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    "Don't have an account? ",
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SignupScreen()),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(44, 40),
                    ),
                    child: Text(
                      'Sign Up',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
