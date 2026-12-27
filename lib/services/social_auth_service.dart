import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';

import 'auth_service.dart';
import 'firestore_service.dart';
import '../screens/auth/complete_social_profile_screen.dart';

/// True only when a real (numeric) Facebook App ID has been pasted into
/// android/app/src/main/res/values/strings.xml. Placeholder values such as
/// REPLACE_WITH_FACEBOOK_APP_ID return false.
bool isFacebookAppIdConfigured(String? appId) {
  final value = (appId ?? '').trim();
  return value.isNotEmpty && RegExp(r'^\d+$').hasMatch(value);
}

/// Dedicated service for Google Sign-In and Facebook Login authentication.
class SocialAuthService {
  SocialAuthService._internal();

  static final SocialAuthService instance = SocialAuthService._internal();

  FirebaseAuth? _authInstance;
  FirebaseAuth get _auth => _authInstance ??= FirebaseAuth.instance;

  GoogleSignIn? _googleSignInInstance;
  GoogleSignIn get _googleSignIn => _googleSignInInstance ??= GoogleSignIn();

  /// Prevent multiple simultaneous login requests.
  bool _isLoggingIn = false;

  /// Perform Google Sign-In with Firebase Authentication.
  ///
  /// Obtains Google OAuth tokens and signs into Firebase with [GoogleAuthProvider.credential].
  /// Returns [UserCredential] on success, or `null` if the user cancelled.
  Future<UserCredential?> signInWithGoogle() async {
    if (_isLoggingIn) {
      return null;
    }
    _isLoggingIn = true;
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled the Google Account selection
        return null;
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      if (googleAuth.idToken == null && googleAuth.accessToken == null) {
        throw Exception('Google authentication tokens could not be retrieved.');
      }

      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException {
      rethrow;
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled' || e.code == 'canceled') {
        return null;
      }
      if (e.code == 'network_error') {
        throw Exception(
          'Network error during Google Sign-In. Please check your internet connection.',
        );
      }
      throw Exception(
        'Google Sign-In failed (${e.code}). ${e.message ?? 'Please try again.'}',
      );
    } catch (e) {
      throw Exception('Google Sign-In failed: ${e.toString()}');
    } finally {
      _isLoggingIn = false;
    }
  }

  /// Perform Facebook Login with Firebase Authentication.
  ///
  /// Obtains Facebook access token and signs into Firebase with [FacebookAuthProvider.credential].
  /// Returns [UserCredential] on success, or `null` if the user cancelled.
  Future<UserCredential?> signInWithFacebook() async {
    if (_isLoggingIn) {
      return null;
    }
    _isLoggingIn = true;
    try {
      // Fail friendly (not crash) while strings.xml still has placeholders.
      String? configuredAppId;
      try {
        configuredAppId = await const MethodChannel(
          'civic_pulse/facebook_config',
        ).invokeMethod<String>('getFacebookAppId');
      } catch (_) {
        configuredAppId = null;
      }
      if (!isFacebookAppIdConfigured(configuredAppId)) {
        throw Exception(
          'Facebook login is not configured yet. Please use email or Google for now.',
        );
      }

      final LoginResult result = await FacebookAuth.instance.login(
        permissions: ['email', 'public_profile'],
      );

      if (result.status == LoginStatus.cancelled) {
        // User cancelled the Facebook login prompt
        return null;
      }

      if (result.status == LoginStatus.failed) {
        final detail = (result.message ?? '').toLowerCase();
        if (detail.contains('network') || detail.contains('connection')) {
          throw Exception(
            'Network error during Facebook login. Please check your internet connection.',
          );
        }
        throw Exception(
          'Facebook login could not be completed. Please try again.',
        );
      }

      final AccessToken? accessToken = result.accessToken;
      if (accessToken == null) {
        throw Exception('Could not retrieve Facebook access token.');
      }

      // Email availability check is handled in the CompleteSocialProfileScreen
      // where Facebook sign-ins with missing email will allow user input.

      final OAuthCredential credential = FacebookAuthProvider.credential(
        accessToken.tokenString,
      );

      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      throw Exception('Facebook Login failed: ${e.toString()}');
    } finally {
      _isLoggingIn = false;
    }
  }

  /// Handles routing after successful Google or Facebook authentication.
  ///
  /// * If `users/{uid}` exists in Firestore: loads profile and routes to destination.
  /// * If `users/{uid}` does not exist (first-time social user): routes to [CompleteSocialProfileScreen].
  Future<void> handleSocialAuthSuccess({
    required BuildContext context,
    required User user,
  }) async {
    final uid = user.uid;

    try {
      final profileMap = await FirestoreService.instance.getUserProfile(uid);

      if (!context.mounted) return;

      if (profileMap != null) {
        // Existing social user: navigate via shared role-based router
        // without creating a duplicate or overwriting their profile.
        await AuthService.instance.navigateAfterAuth(context);
      } else {
        // First-time social user: navigate to Complete Profile screen
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => CompleteSocialProfileScreen(user: user),
          ),
          (route) => false,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;
      final message = mapAuthErrorMessage(e);
      _showErrorMessage(context, message);
    } on FirebaseException catch (e) {
      if (!context.mounted) return;
      // Do NOT treat a Firestore read error as a new user; doing so could
      // overwrite an existing user's role or approval status.
      _showErrorMessage(
        context,
        'Could not load your account profile (${e.code}). Please check your connection and try again.',
      );
    } catch (_) {
      if (!context.mounted) return;
      _showErrorMessage(
        context,
        'Could not verify your account profile. Please check your connection and try again.',
      );
    }
  }

  /// Show a snack bar error message.
  void _showErrorMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Sign out social provider sessions (Google & Facebook).
  Future<void> signOut() async {
    try {
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
    } catch (_) {}

    try {
      await FacebookAuth.instance.logOut();
    } catch (_) {}
  }

  /// Translate FirebaseAuthException code for social login errors.
  String mapAuthErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'account-exists-with-different-credential':
        return 'An account already exists with the same email address using a different sign-in method. Please sign in with your existing provider.';
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'The authentication credentials could not be verified. Please try again.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled yet. Please use email or Google for now.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      default:
        return 'Authentication failed: ${e.message ?? e.code}';
    }
  }
}
