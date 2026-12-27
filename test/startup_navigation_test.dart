// Phase 4 verification for the startup-navigation fix (Fix A + Fix B).
//
// `firebase_auth_platform_interface` is reached directly here only to install
// a test-only signed-in `UserPlatform` snapshot; it is already in the
// dependency graph via `firebase_auth`. No production code is involved.
// ignore_for_file: depend_on_referenced_packages

import 'package:civic_pulse/app.dart';
import 'package:civic_pulse/screens/auth/verification_waiting_screen.dart';
import 'package:civic_pulse/services/auth_service.dart';
import 'package:civic_pulse/services/local_storage_service.dart';
import 'package:civic_pulse/services/user_profile_store.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_test_setup.dart';

/// Test-only stand-in for a signed-in Firebase user.
class _FakeUserPlatform extends UserPlatform {
  _FakeUserPlatform(super.auth, super.multiFactor, super.user);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Test-only no-op second-factor container.
class _FakeMultiFactor extends MultiFactorPlatform {
  _FakeMultiFactor(super.auth);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Installs a signed-in user with [emailVerified] onto FirebaseAuth's delegate.
void _installSignedInUser({required bool emailVerified}) {
  final auth = FirebaseAuth.instance;

  // Force FirebaseAuth to create + initialize its platform delegate, then
  // override the restored session snapshot it reads from.
  expect(auth.currentUser, isNull);

  // ignore: invalid_use_of_protected_member
  final platform = FirebaseAuthPlatform.instance.delegateFor(app: auth.app);
  final multiFactor = _FakeMultiFactor(platform);

  platform.currentUser = _FakeUserPlatform(
    platform,
    multiFactor,
    InternalUserDetails(
      userInfo: InternalUserInfo(
        uid: 'test-uid',
        email: 'citizen@example.com',
        displayName: 'Test Citizen',
        isAnonymous: false,
        isEmailVerified: emailVerified,
        providerId: 'password',
      ),
      providerData: <Map<Object?, Object?>?>[],
    ),
  );
}

void main() {
  setUpAll(initializeTestFirebase);

  tearDown(() {
    // Leave no signed-in user behind for later tests.
    FirebaseAuthPlatform.instance
            // ignore: invalid_use_of_protected_member
            .delegateFor(app: FirebaseAuth.instance.app)
            .currentUser =
        null;
    UserProfileStore.instance.clearProfile();
  });

  // ---------------------------------------------------------------------
  // Fix A: verification gate (three-way decision)
  // ---------------------------------------------------------------------
  group('shouldShowVerificationScreen / needsVerification', () {
    test('no user at all is NOT routed to verification', () {
      // Real getter against the mocked Firebase (currentUser == null).
      expect(AuthService.instance.shouldShowVerificationScreen, isFalse);
      expect(
        AuthService.needsVerification(hasUser: false, emailVerified: false),
        isFalse,
      );
    });

    test('signed-in but unverified user IS routed to verification', () {
      expect(
        AuthService.needsVerification(hasUser: true, emailVerified: false),
        isTrue,
      );
    });

    test('unverified email/password user IS routed to verification', () {
      expect(
        AuthService.needsVerification(
          hasUser: true,
          emailVerified: false,
          providerIds: const ['password'],
        ),
        isTrue,
      );
    });

    test('unverified Facebook user is NOT trapped in verification', () {
      expect(
        AuthService.needsVerification(
          hasUser: true,
          emailVerified: false,
          providerIds: const ['facebook.com'],
        ),
        isFalse,
      );
    });

    test('unverified Google user is NOT trapped in verification', () {
      expect(
        AuthService.needsVerification(
          hasUser: true,
          emailVerified: false,
          providerIds: const ['google.com'],
        ),
        isFalse,
      );
    });

    test('signed-in and verified user is NOT routed to verification', () {
      expect(
        AuthService.needsVerification(hasUser: true, emailVerified: true),
        isFalse,
      );
    });

    test('real getter reflects a signed-in unverified user', () {
      _installSignedInUser(emailVerified: false);
      expect(AuthService.instance.shouldShowVerificationScreen, isTrue);
    });

    test('real getter reflects a signed-in verified user', () {
      _installSignedInUser(emailVerified: true);
      expect(AuthService.instance.shouldShowVerificationScreen, isFalse);
    });
  });

  // ---------------------------------------------------------------------
  // Authenticated unverified users still see the verification screen
  // ---------------------------------------------------------------------
  testWidgets(
    'authenticated but unverified user opens VerificationWaitingScreen',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalStorageService.instance.init();
      _installSignedInUser(emailVerified: false);

      await tester.pumpWidget(const CivicPulseApp());
      // Splash always appears first, then routes after its delay.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump();

      expect(find.byType(VerificationWaitingScreen), findsOneWidget);
      expect(find.text('Check Your Email'), findsOneWidget);
    },
  );

  // ---------------------------------------------------------------------
  // Verified users retain correct role-based navigation
  // ---------------------------------------------------------------------
  group('role-based destination (verified users)', () {
    late UserProfileStore store;

    setUp(() {
      store = UserProfileStore.instance;
      store.clearProfile();
    });

    test('citizen goes to the citizen dashboard', () {
      store.updateProfile(role: 'Citizen');
      expect(AuthService.instance.getCurrentDestination(), 'citizen_dashboard');
    });

    test('unapproved worker goes to pending approval', () {
      store.updateProfile(role: 'Worker', workerApproved: false);
      expect(
        AuthService.instance.getCurrentDestination(),
        'worker_pending_approval',
      );
    });

    test('approved worker goes to the worker dashboard', () {
      store.updateProfile(role: 'Worker', workerApproved: true);
      expect(AuthService.instance.getCurrentDestination(), 'worker_dashboard');
    });

    test('authorized admin goes to the admin dashboard', () {
      store.updateProfile(role: 'Admin', adminAuthorized: true);
      expect(AuthService.instance.getCurrentDestination(), 'admin_dashboard');
    });

    test('unauthorized admin falls back to the citizen dashboard', () {
      store.updateProfile(role: 'Admin', adminAuthorized: false);
      expect(AuthService.instance.getCurrentDestination(), 'citizen_dashboard');
    });
  });

  // ---------------------------------------------------------------------
  // Fix B: persistent first-launch / onboarding-completed flag
  // ---------------------------------------------------------------------
  group('onboarding-completed flag', () {
    test('defaults to false on a fresh install', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalStorageService.instance.init();
      expect(LocalStorageService.instance.hasCompletedOnboarding, isFalse);
    });

    test('reads true when the completed flag is persisted', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'civic_pulse_onboarding_completed': true,
      });
      await LocalStorageService.instance.init();
      expect(LocalStorageService.instance.hasCompletedOnboarding, isTrue);
    });

    test('markOnboardingCompleted persists the flag', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await LocalStorageService.instance.init();
      expect(LocalStorageService.instance.hasCompletedOnboarding, isFalse);

      await LocalStorageService.instance.markOnboardingCompleted();
      expect(LocalStorageService.instance.hasCompletedOnboarding, isTrue);
    });
  });
}
