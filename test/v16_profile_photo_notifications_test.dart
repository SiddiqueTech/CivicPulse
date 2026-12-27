import 'dart:convert';
import 'dart:typed_data';

import 'package:civic_pulse/screens/auth/signup_screen.dart';
import 'package:civic_pulse/screens/citizen/edit_profile_screen.dart';
import 'package:civic_pulse/services/profile_photo.dart';
import 'package:civic_pulse/services/push_notification_service.dart';
import 'package:civic_pulse/services/user_profile_store.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/widgets/app_drawer.dart';
import 'package:civic_pulse/widgets/notification_diagnostics_card.dart';
import 'package:civic_pulse/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// v16: profile pictures (Admin asset fallback only for Admin,
/// uploaded > social URL > Admin asset > initials, 150 KB base64 cap)
/// and notification hardening (token-registration decision +
/// diagnostics card). No Firebase needed: pure helpers + injected
/// diagnostics callbacks.
void main() {
  group('avatar fallback priority', () {
    final bytes = Uint8List.fromList([1, 2, 3]);

    test('uploaded photo wins for every role', () {
      for (final role in ['Admin', 'Citizen', 'Worker']) {
        expect(
          resolveAvatarSource(
            imageBytes: bytes,
            imageUrl: 'https://example.com/p.jpg',
            role: role,
          ),
          AvatarSource.uploaded,
        );
      }
    });

    test('social URL wins over Admin asset and initials', () {
      expect(
        resolveAvatarSource(
          imageUrl: 'https://example.com/p.jpg',
          role: 'Admin',
        ),
        AvatarSource.socialUrl,
      );
      expect(
        resolveAvatarSource(
          imageUrl: 'https://example.com/p.jpg',
          role: 'Citizen',
        ),
        AvatarSource.socialUrl,
      );
    });

    test('Admin asset is Admin-only; Citizen/Worker get initials', () {
      expect(resolveAvatarSource(role: 'Admin'), AvatarSource.adminAsset);
      expect(resolveAvatarSource(role: 'Citizen'), AvatarSource.initials);
      expect(resolveAvatarSource(role: 'Worker'), AvatarSource.initials);
      // Blank URL does not count as a social photo.
      expect(
        resolveAvatarSource(imageUrl: '  ', role: 'Worker'),
        AvatarSource.initials,
      );
      expect(
        resolveAvatarSource(imageBytes: Uint8List(0), role: 'Citizen'),
        AvatarSource.initials,
      );
    });

    test('initials from name', () {
      expect(initialsForName('Muhammad Siddique'), 'MS');
      expect(initialsForName('Citizen'), 'C');
      expect(initialsForName('  '), '?');
      expect(initialsForName('a b c'), 'AC');
    });
  });

  group('profile photo cap helper', () {
    test('round-trips a photo within the cap', () {
      final bytes = Uint8List.fromList(List<int>.filled(1024, 7));
      final encoded = encodeProfilePhoto(bytes);
      expect(encoded, isNotNull);
      expect(encoded!.length, lessThan(maxProfilePhotoBase64Chars));
      expect(decodeProfilePhoto(encoded), bytes);
    });

    test('exactly at cap passes, over cap is rejected', () {
      final atCap = Uint8List(maxProfilePhotoBytes);
      expect(isProfilePhotoWithinCap(atCap), isTrue);
      expect(encodeProfilePhoto(atCap), isNotNull);
      expect(
        encodeProfilePhoto(atCap)!.length,
        lessThan(maxProfilePhotoBase64Chars),
      );

      final overCap = Uint8List(maxProfilePhotoBytes + 1);
      expect(isProfilePhotoWithinCap(overCap), isFalse);
      expect(encodeProfilePhoto(overCap), isNull);
    });

    test('empty/corrupt/oversized stored values decode to null', () {
      expect(encodeProfilePhoto(null), isNull);
      expect(encodeProfilePhoto(Uint8List(0)), isNull);
      expect(decodeProfilePhoto(null), isNull);
      expect(decodeProfilePhoto(''), isNull);
      expect(decodeProfilePhoto('!!!not-base64!!!'), isNull);
      final oversized = base64Encode(Uint8List(maxProfilePhotoBytes + 10));
      expect(decodeProfilePhoto(oversized), isNull);
    });
  });

  group('token registration decision', () {
    final now = DateTime(2026, 12, 26, 15);

    bool decide({
      String currentUid = 'admin1',
      String? registeredUid = 'admin1',
      DateTime? lastAttempt,
      bool force = false,
      String? storedToken,
      String? currentToken,
      bool storedTokenKnown = false,
    }) => PushNotificationService.shouldRegisterToken(
      currentUid: currentUid,
      registeredUid: registeredUid,
      lastAttempt: lastAttempt ?? now,
      now: now,
      force: force,
      storedToken: storedToken,
      currentToken: currentToken,
      storedTokenKnown: storedTokenKnown,
    );

    test('forced registration always runs (login/test)', () {
      expect(decide(force: true), isTrue);
    });

    test('role switch on one phone registers the new account', () {
      expect(decide(currentUid: 'citizen1', registeredUid: 'admin1'), isTrue);
      expect(decide(registeredUid: null), isTrue);
    });

    test('same account within 5 minutes is throttled', () {
      expect(decide(), isFalse);
      expect(
        decide(lastAttempt: now.subtract(const Duration(minutes: 6))),
        isTrue,
      );
    });

    test('missing or stale stored token repairs despite throttle', () {
      expect(
        decide(storedTokenKnown: true, storedToken: null, currentToken: 't1'),
        isTrue,
      );
      expect(
        decide(
          storedTokenKnown: true,
          storedToken: 'old-install-token',
          currentToken: 'new-token',
        ),
        isTrue,
      );
    });

    test('matching stored token needs no write', () {
      expect(
        decide(storedTokenKnown: true, storedToken: 't1', currentToken: 't1'),
        isFalse,
      );
    });
  });

  group('widgets', () {
    Future<void> pumpAt320(WidgetTester tester, Widget home) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: home,
        ),
      );
      await tester.pump();
    }

    testWidgets('citizen/worker avatars show initials, never Admin asset', (
      tester,
    ) async {
      await pumpAt320(
        tester,
        const Scaffold(
          body: Row(
            children: [
              ProfileAvatar(name: 'Ali Raza', role: 'Citizen'),
              ProfileAvatar(name: 'Bilal Ahmed', role: 'Worker'),
            ],
          ),
        ),
      );
      expect(find.text('AR'), findsOneWidget);
      expect(find.text('BA'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('admin avatar uses bundled asset; drawer infers role', (
      tester,
    ) async {
      await pumpAt320(
        tester,
        const Scaffold(
          body: Column(
            children: [
              ProfileAvatar(name: 'Muhammad Siddique', role: 'Admin'),
              CivicDrawerHeader(
                name: 'Worker One',
                email: 'w@example.com',
                role: 'Worker · CivicPulse',
              ),
            ],
          ),
        ),
      );
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      expect(images, hasLength(1));
      expect((images.single.image as AssetImage).assetName, adminProfileAsset);
      expect(find.text('WO'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('diagnostics card shows token state and test counts', (
      tester,
    ) async {
      await pumpAt320(
        tester,
        Scaffold(
          body: ListView(
            children: [
              NotificationDiagnosticsCard(
                diagnosticsLoader: () async => PushDiagnostics(
                  permissionAllowed: true,
                  tokenRegistered: false,
                  profileFound: true,
                  storedRole: 'Admin',
                  adminAuthorized: true,
                ),
                testSender: () async => const PushTestResult(
                  ok: true,
                  message: 'Test notification sent.',
                  recipients: 1,
                  sent: 1,
                  failed: 0,
                  reason: 'sent',
                  adminRecipients: 1,
                  adminsWithToken: 1,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Permission: Allowed'), findsOneWidget);
      expect(
        find.textContaining('Token registered on this account: No'),
        findsOneWidget,
      );
      expect(find.textContaining('Token last updated: Never'), findsOneWidget);
      expect(
        find.textContaining('Stored role / admin authorized: Admin / Yes'),
        findsOneWidget,
      );

      await tester.tap(find.text('Test notification'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Test notification sent.'), findsOneWidget);
      expect(
        find.textContaining('recipients: 1, sent: 1, failed: 0'),
        findsOneWidget,
      );
      expect(
        find.textContaining('would go to 1 admin(s), 1 with a saved token'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('signup and edit profile fit 320dp at 1.3x text', (
      tester,
    ) async {
      UserProfileStore.instance.clearProfile();
      addTearDown(UserProfileStore.instance.clearProfile);
      await pumpAt320(tester, const SignupScreen());
      expect(find.text('Add profile photo'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await pumpAt320(tester, const EditProfileScreen());
      expect(find.text('Add profile photo'), findsOneWidget);
      expect(find.text('Save Changes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
