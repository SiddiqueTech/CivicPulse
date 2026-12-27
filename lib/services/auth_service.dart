import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/department.dart';
import 'user_profile_store.dart';
import 'firestore_service.dart';
import 'social_auth_service.dart';
import 'profile_photo.dart';
import 'push_notification_service.dart';
import 'worker_approval.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/verification_waiting_screen.dart';
import '../screens/auth/worker_pending_approval_screen.dart';
import '../screens/citizen/citizen_dashboard_screen.dart';
import '../screens/worker/worker_dashboard_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';

/// Centralized authentication service that handles:
/// - Firebase auth state changes
/// - Email verification status (including app-resume re-checks)
/// - Firestore user profile loading (never auto-creating profiles)
/// - Role-based navigation
///
/// This service is initialized once early in the app lifecycle
/// (`main()` calls [init] before `runApp`, after `Firebase.initializeApp`).
class AuthService with ChangeNotifier, WidgetsBindingObserver {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  // Firebase auth - resolved lazily on first use so that constructing this
  // service does not require Firebase to be initialized yet (e.g. in widget
  // tests). Production calls Firebase.initializeApp() in main() before any
  // auth method runs, so runtime behavior is unchanged.
  FirebaseAuth? _authInstance;
  FirebaseAuth get _auth => _authInstance ??= FirebaseAuth.instance;

  // Current user profile from local store
  UserProfileStore profileStore = UserProfileStore.instance;

  // Auth state stream subscription
  StreamSubscription<User?>? _authSubscription;

  // Guards against overlapping reload/resume work.
  bool _reloadInFlight = false;

  // -----------------------------------------------------------------------
  // Lifecycle
  // -----------------------------------------------------------------------

  /// Initialize the auth service: bind to the restored Firebase session,
  /// subscribe to auth state changes, and observe app lifecycle so email
  /// verification is re-checked when the user returns from their email app.
  ///
  /// `main()` awaits this before `runApp`, so the startup route is only chosen
  /// once Firebase Auth is usable.
  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);

    _authSubscription = _auth.authStateChanges().listen(_onAuthStateChanged);

    // Session restoration: resolve the restored user. This is synchronous once
    // Firebase core has been initialized, so it cannot hang.
    final restoredUser = _auth.currentUser;
    if (restoredUser != null) {
      notifyListeners();
      // Refresh + sync profile in the background; never blocks first frame.
      unawaited(_reloadAndSync());
    }
  }

  /// Dispose the subscription when no longer needed
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    super.dispose();
  }

  /// Called when the app returns to the foreground (e.g. after the user clicks
  /// a verification link in their email app/browser).
  ///
  /// Re-loads the Firebase user and re-checks `emailVerified`. The current
  /// user object is NOT assumed to be up to date. Does not itself navigate;
  /// screens observing this service or their own lifecycle handle routing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_reloadAndSync());
    }
  }

  // -----------------------------------------------------------------------
  // Auth state
  // -----------------------------------------------------------------------

  /// Called when auth state changes (user signs in/out)
  void _onAuthStateChanged(User? user) {
    if (user != null) {
      // User is signed in - load their profile. Never auto-creates a profile.
      unawaited(_loadUserProfile(user));
    } else {
      // User is signed out - clear profile
      profileStore.clearProfile();
      notifyListeners();
    }
  }

  /// Reload the current Firebase user from the server and re-sync local state.
  Future<void> _reloadAndSync() async {
    if (_reloadInFlight) return;
    _reloadInFlight = true;
    try {
      await reloadCurrentUser();
    } finally {
      _reloadInFlight = false;
    }
  }

  /// Refresh Firebase user information using `reload()`, re-read email
  /// verification status, persist it, and re-load the Firestore profile.
  ///
  /// Returns the refreshed current user (or null when signed out). Never
  /// throws; failures leave local state unchanged.
  Future<User?> reloadCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      await user.reload();
    } catch (_) {
      // Network/session problems: keep cached user, do not crash.
    }

    final refreshed = _auth.currentUser ?? user;

    // Sync email verification into Firestore + local profile.
    await _syncEmailVerification(refreshed);

    await _loadUserProfile(refreshed);
    return refreshed;
  }

  /// Persist `emailVerified` to Firestore and the local profile store.
  Future<void> _syncEmailVerification(User user) async {
    profileStore.updateProfile(
      emailVerified: user.emailVerified,
      hasProfile: profileStore.profile.hasProfile,
    );
    try {
      await FirestoreService.instance.updateEmailVerificationStatus(
        user.uid,
        user.emailVerified,
      );
    } catch (_) {
      // Profile doc may not exist yet / permission issue - not fatal here.
    }
  }

  /// Public: mark email verification result for the current user.
  Future<void> syncEmailVerified(bool verified) async {
    final user = _auth.currentUser;
    if (user == null) return;
    profileStore.updateProfile(emailVerified: verified);
    try {
      await FirestoreService.instance.updateEmailVerificationStatus(
        user.uid,
        verified,
      );
    } catch (_) {}
    notifyListeners();
  }

  // -----------------------------------------------------------------------
  // Profile loading
  // -----------------------------------------------------------------------

  /// Load the Firestore profile for [user] into [profileStore].
  ///
  /// Returns `true` when a `users/{uid}` document was found, `false` when the
  /// profile is missing OR could not be read. Crucially this NEVER creates a
  /// profile and NEVER fabricates a role - a missing profile must not open an
  /// incorrect dashboard.
  Future<bool> loadUserProfile(User user) => _loadUserProfile(user);

  Future<bool> _loadUserProfile(User user) async {
    try {
      final profile = await FirestoreService.instance.getUserProfile(user.uid);
      if (profile != null) {
        final role = (profile['role'] as String?)?.trim();
        final emailVerified = (_auth.currentUser ?? user).emailVerified;
        // Worker approval gate: a Worker enters only after Admin approval.
        // Explicit Pending/false is held; Rejected is held; a legacy worker
        // document with neither field is treated as approved so long-standing
        // workers are not trapped (see worker_approval.dart).
        final workerApproved =
            workerApprovalFromProfile(profile) == WorkerApprovalState.approved;
        // Profile photo: uploaded base64 wins, then the stored social
        // URL, then the auth provider's photoURL (older social
        // accounts). Explicitly cleared when absent so a previous
        // account's photo never leaks into this session on a shared
        // phone.
        final photoBytes = decodeProfilePhoto(
          profile['profileImageBase64'] as String?,
        );
        final photoUrl =
            (profile['profileImageUrl'] as String?)?.trim().isNotEmpty == true
            ? (profile['profileImageUrl'] as String).trim()
            : user.photoURL;
        profileStore.updateProfile(
          uid: user.uid,
          name: (profile['name'] as String?) ?? user.displayName ?? '',
          email: (profile['email'] as String?) ?? user.email ?? '',
          phone: (profile['phone'] as String?) ?? profileStore.profile.phone,
          imageBytes: photoBytes,
          clearImage: photoBytes == null,
          profileImageUrl: photoUrl,
          clearProfileImageUrl: photoUrl == null || photoUrl.isEmpty,
          role: (role != null && role.isNotEmpty) ? role : '',
          department: departmentNameFor(workerDepartmentId(profile)).isEmpty
              ? null
              : departmentNameFor(workerDepartmentId(profile)),
          departmentId: workerDepartmentId(profile).isEmpty
              ? null
              : workerDepartmentId(profile),
          adminAuthorized: profile['adminAuthorized'] as bool? ?? false,
          workerApproved: workerApproved,
          hasProfile: true,
          emailVerified: emailVerified,
          status: profile['status'] as String?,
        );
        // The profile document exists now, so a push-token save that
        // previously failed (missing doc / stale token) can succeed.
        // This checks the stored token against this device and only
        // rewrites it when missing or different.
        unawaited(PushNotificationService.instance.ensureTokenUpToDate());
        // A document without a role is still "missing role information".
        notifyListeners();
        return true;
      }

      // No Firestore profile exists. Handle safely: mark missing, do NOT
      // fabricate a Citizen/Admin profile, do NOT open a dashboard.
      profileStore.updateProfile(
        uid: user.uid,
        emailVerified: user.emailVerified,
        hasProfile: false,
        clearImage: true,
        clearProfileImageUrl: true,
      );
      notifyListeners();
      return false;
    } catch (_) {
      // Firestore permission-denied / network / etc. Treat as unknown profile.
      profileStore.updateProfile(uid: user.uid, hasProfile: false);
      notifyListeners();
      return false;
    }
  }

  // -----------------------------------------------------------------------
  // Routing
  // -----------------------------------------------------------------------

  /// Get the current user's role-based destination.
  ///
  /// Values: `citizen`, `admin_dashboard`, `worker_pending`, `worker_dashboard`,
  /// `profile_missing`. Unknown roles or missing profiles are NEVER mapped to a
  /// dashboard. An Admin without `adminAuthorized` falls back to `citizen`
  /// (least privilege); it never gains admin access.
  String getRoleBasedDestination() {
    final profile = profileStore.profile;

    if (!profile.hasRole) {
      return 'profile_missing';
    }

    switch (profile.role.trim()) {
      case 'Admin':
        if (profile.isAdmin && profile.adminAuthorized) {
          return 'admin_dashboard';
        }
        // Unauthorized admin - safe least-privilege fallback.
        return 'citizen';
      case 'Worker':
        if (profile.workerApproved) {
          return 'worker_dashboard';
        }
        return 'worker_pending';
      case 'Citizen':
        return 'citizen';
      default:
        return 'profile_missing';
    }
  }

  /// Get the full screen name for the current role-based destination
  String getCurrentDestination() {
    final dest = getRoleBasedDestination();
    switch (dest) {
      case 'citizen':
        return 'citizen_dashboard';
      case 'worker_pending':
        return 'worker_pending_approval';
      case 'worker_dashboard':
        return 'worker_dashboard';
      case 'admin_dashboard':
        return 'admin_dashboard';
      case 'profile_missing':
        return 'profile_missing';
      default:
        return 'citizen_dashboard';
    }
  }

  /// Single shared post-authentication router.
  ///
  /// Reloads the Firebase user, re-checks email verification, retrieves the
  /// Firestore profile, and navigates to exactly one destination:
  ///
  /// * no user            -> Login
  /// * unverified email   -> Email Verification screen
  /// * Citizen            -> Citizen Dashboard
  /// * Admin (authorized) -> Admin Dashboard
  /// * Worker pending     -> Worker Pending Approval
  /// * Worker approved    -> Worker Dashboard
  /// * missing profile    -> Login (safe; never an incorrect dashboard)
  ///
  /// Uses `pushAndRemoveUntil` so repeated calls cannot stack duplicate routes.
  Future<void> navigateAfterAuth(BuildContext context) async {
    if (!context.mounted) return;

    final user = _auth.currentUser;
    if (user == null) {
      _goToLogin(context);
      return;
    }

    // Refresh Firebase user information; never assume current user is fresh.
    try {
      await user.reload();
    } catch (_) {
      // Keep cached user on transient failure.
    }
    final refreshed = _auth.currentUser ?? user;

    // Hard gate: unverified email/password accounts can never reach a
    // protected dashboard. Facebook/Google users authenticated through their
    // provider, so Firebase's emailVerified flag must not trap them here.
    if (userNeedsVerification(refreshed)) {
      if (context.mounted) _goToVerification(context);
      return;
    }

    await _syncEmailVerification(refreshed);
    var hasProfile = await _loadUserProfile(refreshed);
    if (!hasProfile) {
      // Safe recovery: retry the read once (transient read / propagation).
      hasProfile = await _loadUserProfile(refreshed);
    }
    if (!context.mounted) return;

    if (!hasProfile || !profileStore.profile.hasRole) {
      _goToLoginWithMessage(
        context,
        'Your account profile could not be found. Please try again or '
        'contact support.',
      );
      return;
    }

    // Login succeeded and the profile exists: force-register this
    // device's push token for THIS account (covers role switching on
    // one phone and tokens the worker cleared as stale). Not awaited
    // so navigation is never delayed by permission/token work.
    unawaited(
      PushNotificationService.instance.registerForCurrentUser(force: true),
    );

    switch (getRoleBasedDestination()) {
      case 'admin_dashboard':
        _pushReplaceAll(context, const AdminDashboardScreen());
      case 'worker_dashboard':
        _pushReplaceAll(context, const WorkerDashboardScreen());
      case 'worker_pending':
        final profile = profileStore.profile;
        _pushReplaceAll(
          context,
          WorkerPendingApprovalScreen(
            name: profile.name.isNotEmpty ? profile.name : 'CivicPulse Worker',
            department: profile.department ?? 'Public Works',
          ),
        );
      case 'citizen':
        _pushReplaceAll(context, const CitizenDashboardScreen());
      default:
        // 'profile_missing' or anything unknown: never open a dashboard.
        _goToLoginWithMessage(
          context,
          'Your account profile is incomplete. Please try again or contact '
          'support.',
        );
    }
  }

  void _pushReplaceAll(BuildContext context, Widget screen) {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => screen),
      (route) => false,
    );
  }

  void _goToLogin(BuildContext context) {
    _pushReplaceAll(context, const LoginScreen());
  }

  void _goToLoginWithMessage(BuildContext context, String message) {
    _pushReplaceAll(context, LoginScreen(message: message));
  }

  void _goToVerification(BuildContext context) {
    _pushReplaceAll(context, const VerificationWaitingScreen());
  }

  // -----------------------------------------------------------------------
  // Sign out
  // -----------------------------------------------------------------------

  /// Sign out of Firebase and social auth providers, clear local profile, reset session state.
  Future<void> logout() async {
    // Stop this device receiving the outgoing user's pushes.
    await PushNotificationService.instance.unregisterCurrentUser();
    try {
      await SocialAuthService.instance.signOut();
    } catch (_) {}
    try {
      await _auth.signOut();
    } catch (_) {
      // Even if sign-out reports an error, clear local state.
    }
    profileStore.clearProfile();
    notifyListeners();
  }

  // -----------------------------------------------------------------------
  // Verification helpers
  // -----------------------------------------------------------------------

  /// Determine if the current user should see the verification waiting screen.
  ///
  /// Only a signed-in user with an unverified email belongs there. A missing
  /// user means "not signed in" - the normal startup path - never "waiting for
  /// verification".
  bool get shouldShowVerificationScreen =>
      userNeedsVerification(_auth.currentUser);

  /// Whether [user] must complete email verification before using the app.
  static bool userNeedsVerification(User? user) => needsVerification(
    hasUser: user != null,
    emailVerified: user?.emailVerified ?? false,
    providerIds:
        user?.providerData.map((info) => info.providerId) ?? const <String>[],
  );

  /// The verification gate expressed as plain inputs, so the three-way decision
  /// can be unit tested without a live Firebase session.
  ///
  /// * No user at all                 -> false (normal startup)
  /// * Password user, unverified      -> true  (waiting for the email link)
  /// * Facebook/Google user           -> false (provider authenticated them;
  ///   Firebase may still report emailVerified=false, e.g. for Facebook)
  /// * Signed in, verified            -> false (role-based dashboard)
  @visibleForTesting
  static bool needsVerification({
    required bool hasUser,
    required bool emailVerified,
    Iterable<String> providerIds = const <String>[],
  }) {
    if (!hasUser || emailVerified) return false;
    const socialProviders = {'facebook.com', 'google.com'};
    return !providerIds.any(socialProviders.contains);
  }

  /// Get the verification status text for display
  String getVerificationStatusText() {
    final user = _auth.currentUser;
    if (user == null) return 'Not logged in';
    if (!userNeedsVerification(user)) return 'Email verified';
    return 'Email not verified - check your inbox';
  }
}
