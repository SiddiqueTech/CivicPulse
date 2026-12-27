import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;

import '../config/notification_config.dart';
import '../firebase_options.dart';

/// Background/terminated FCM handler.
///
/// Messages sent by the worker contain a notification payload, so Android
/// displays them automatically while the app is closed. This handler only
/// makes sure Firebase is initialized in the background isolate; it does
/// not show a second local notification (that would duplicate the alert).
@pragma('vm:entry-point')
Future<void> civicPulseBackgroundMessageHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // Already initialized, or unavailable in this isolate. The system
    // still displays the notification payload.
  }
}

/// Snapshot shown on the Admin Notifications diagnostics card. Never
/// contains the FCM token value itself — only whether one is saved.
class PushDiagnostics {
  const PushDiagnostics({
    required this.permissionAllowed,
    required this.tokenRegistered,
    required this.profileFound,
    this.tokenUpdatedAt,
    this.storedRole,
    this.adminAuthorized,
    this.detail,
  });

  final bool permissionAllowed;

  /// True only when `users/{uid}.fcmToken` exists AND matches this
  /// device's current token. False here (after Admin login) is the
  /// exact state that makes closed-app pushes impossible.
  final bool tokenRegistered;
  final bool profileFound;
  final DateTime? tokenUpdatedAt;

  /// Role exactly as stored on the profile document (casing matters:
  /// the worker queries role == 'Admin').
  final String? storedRole;
  final bool? adminAuthorized;
  final String? detail;
}

/// Result of the self-only test push, with the worker's counts so a
/// failure says WHERE it failed (no token vs FCM rejected vs no admin
/// recipient resolved) instead of failing silently.
class PushTestResult {
  const PushTestResult({
    required this.ok,
    required this.message,
    this.recipients = 0,
    this.sent = 0,
    this.failed = 0,
    this.noToken = 0,
    this.reason,
    this.stage,
    this.adminRecipients,
    this.adminsWithToken,
  });

  final bool ok;
  final String message;
  final int recipients;
  final int sent;
  final int failed;
  final int noToken;
  final String? reason;

  /// Worker failure stage (config/oauth/firestore/fcm/auth) when the
  /// server answered with a diagnostic error instead of counts.
  final String? stage;

  /// How many authorized admins the worker's new_report query resolves,
  /// and how many of them have a saved token. If the test push arrives
  /// but a friend's report does not, these two numbers separate a
  /// recipient-query problem (0 here) from a citizen-side problem.
  final int? adminRecipients;
  final int? adminsWithToken;
}

/// Free push notifications for CivicPulse (FCM + free Cloudflare Worker).
///
/// Responsibilities:
/// * request notification permission after login and save the device FCM
///   token on the signed-in user's own profile (`users/{uid}.fcmToken`),
/// * show foreground pushes as local notifications,
/// * ask the free worker to send a push after successful app actions.
///   Callers AWAIT this (with a short internal timeout + one retry): a
///   purely fire-and-forget call is silently dropped when the user closes
///   the app right after submitting, and an unchecked HTTP response hid
///   a misconfigured worker (HTTP 500 on every push) for days. It never
///   throws, so the main action still succeeds if push fails.
class PushNotificationService with WidgetsBindingObserver {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  /// Used to open the in-app notifications screen when a push is tapped.
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  String? _registeredUid;
  DateTime? _lastRegisterAttempt;

  /// UID whose token save failed (e.g. profile doc did not exist yet).
  /// Retried after the profile loads — never by creating a partial
  /// profile document, which would break profile-existence checks.
  String? _pendingTokenUid;
  Future<void>? _ensureInFlight;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Re-register on every return to the foreground: covers permission
  /// granted later in system Settings, email verified while the app was
  /// backgrounded, and a token the worker cleared as stale. Throttled
  /// inside [registerForCurrentUser] so this is not a write per resume.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Stored-vs-current token check, not the throttled register: if
      // the worker cleared this token as stale (or it rotated after a
      // reinstall) while the app was backgrounded, resume must repair
      // it immediately instead of waiting out the throttle.
      unawaited(ensureTokenUpToDate());
    }
  }

  /// Sets up local notifications, FCM listeners and token registration.
  /// Safe to call once from `main()`; failures never crash app startup.
  /// Each part is isolated: a local-notification failure must not stop
  /// token registration (that would silently disable all pushes).
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      FirebaseMessaging.onBackgroundMessage(civicPulseBackgroundMessageHandler);
    } catch (error) {
      debugPrint('Push background handler setup failed: $error');
    }

    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {
      // No binding yet in some test contexts; resume re-registration is
      // a robustness extra, not a requirement.
    }

    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/launcher_icon',
      );
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
        onDidReceiveNotificationResponse: (_) => _openNotifications(),
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          civicPulseNotificationChannelId,
          civicPulseNotificationChannelName,
          description: civicPulseNotificationChannelDescription,
          importance: Importance.high,
        ),
      );

      // Foreground: FCM does not display notification payloads itself,
      // so show them as local notifications on the same channel.
      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _showForegroundNotification,
      );

      // Background tap: app was running but not in the foreground.
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        (_) => _openNotifications(),
      );

      // Terminated tap: app was closed and the push launched it. Wait a
      // moment so the first route (splash/dashboard) exists first.
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        Future<void>.delayed(const Duration(seconds: 2), _openNotifications);
      }
    } catch (error) {
      // Foreground display may be unavailable, but token registration
      // below must still run or closed-app pushes can never arrive.
      debugPrint('Push local-notification setup failed: $error');
    }

    try {
      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          unawaited(
            _saveToken(uid, token).then((saved) {
              if (saved) _registeredUid = uid;
            }),
          );
        }
      });

      // Register whenever a verified user is signed in (login or restored
      // session). Permission is only requested for signed-in users.
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen((
        user,
      ) {
        if (user != null && _canRegister(user)) {
          unawaited(registerForCurrentUser());
        } else {
          _registeredUid = null;
        }
      });

      final current = FirebaseAuth.instance.currentUser;
      if (current != null && _canRegister(current)) {
        unawaited(registerForCurrentUser());
      }
    } catch (error) {
      debugPrint('Push token-registration setup failed: $error');
    }
  }

  /// Verified email/password users and Facebook/Google users (whose
  /// provider authenticated them) may register for push notifications.
  static bool _canRegister(User user) =>
      user.emailVerified ||
      user.providerData.any(
        (info) =>
            info.providerId == 'facebook.com' ||
            info.providerId == 'google.com',
      );

  /// Pure decision for token (re)registration, unit-tested:
  /// * forced (login success / test button) always registers;
  /// * a different account than last time always registers (role
  ///   switching on one phone must save EACH account's token);
  /// * a missing stored token, or one that differs from this device's
  ///   current token (reinstall/rotation/stale-clear), registers;
  /// * otherwise repeat calls for the same account within 5 minutes
  ///   are skipped so resume does not write on every foreground.
  @visibleForTesting
  static bool shouldRegisterToken({
    required String currentUid,
    required String? registeredUid,
    required DateTime? lastAttempt,
    required DateTime now,
    bool force = false,
    String? storedToken,
    String? currentToken,
    bool storedTokenKnown = false,
  }) {
    if (force) return true;
    if (registeredUid != currentUid) return true;
    if (storedTokenKnown) {
      final stored = storedToken?.trim() ?? '';
      if (stored.isEmpty) return true;
      if (currentToken != null &&
          currentToken.isNotEmpty &&
          stored != currentToken) {
        return true;
      }
      // Stored token matches this device: nothing to repair.
      if (currentToken != null && currentToken.isNotEmpty) return false;
    }
    if (lastAttempt != null &&
        now.difference(lastAttempt) < const Duration(minutes: 5)) {
      return false;
    }
    return true;
  }

  /// Requests permission (gracefully) and saves this device's FCM token on
  /// the current user's profile so the free worker can reach this device.
  ///
  /// Called on login (forced), app start and — via
  /// [ensureTokenUpToDate] — every foreground resume. The token field
  /// name (`fcmToken`) and the own-profile update path match
  /// `firestore.rules`: `fcmToken`/`fcmTokenUpdatedAt` are not in
  /// `protectedProfileFields()`, so the signed-in owner may update
  /// them. If the save fails (missing profile doc, unpublished rules),
  /// the account is NOT marked registered, so the next login/resume
  /// retries instead of the throttle hiding the failure.
  Future<void> registerForCurrentUser({bool force = false}) async {
    if (kIsWeb) return;
    var user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final now = DateTime.now();
    if (!shouldRegisterToken(
      currentUid: user.uid,
      registeredUid: _registeredUid,
      lastAttempt: _lastRegisterAttempt,
      now: now,
      force: force,
    )) {
      return;
    }
    _lastRegisterAttempt = now;

    try {
      if (!_canRegister(user)) {
        // Email may have been verified while the app was backgrounded;
        // the cached user object would still say unverified.
        try {
          await user.reload();
          user = FirebaseAuth.instance.currentUser;
        } catch (_) {
          // Offline etc.: keep the cached state and try again on resume.
        }
        if (user == null || !_canRegister(user)) return;
      }

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) {
        // Still save the token below: if the user later enables
        // notifications in system Settings, pushes start working
        // immediately instead of waiting for a fresh login. Android
        // simply does not display them while permission is denied.
        debugPrint(
          'Notification permission not granted '
          '(${settings.authorizationStatus}); token saved anyway.',
        );
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) {
        debugPrint('FCM getToken returned empty; push token not saved.');
        return;
      }
      final saved = await _saveToken(user.uid, token);
      if (saved) {
        _registeredUid = user.uid;
        if (_pendingTokenUid == user.uid) _pendingTokenUid = null;
      }
    } catch (error) {
      debugPrint('Could not register for push notifications: $error');
    }
  }

  /// Repairs the stored token when it is missing or stale.
  ///
  /// Reads the signed-in user's own profile document and compares its
  /// `fcmToken` with this device's current token; registers (forced)
  /// only when they differ. Called after the profile loads, when the
  /// Admin dashboard opens, and on every resume. If the profile
  /// document does not exist, nothing is created here — a partial doc
  /// would break profile-existence/role checks — the retry is left
  /// pending until a profile load succeeds.
  Future<void> ensureTokenUpToDate() {
    if (kIsWeb) return Future<void>.value();
    final inFlight = _ensureInFlight;
    if (inFlight != null) return inFlight;
    final future = _ensureTokenUpToDate();
    _ensureInFlight = future;
    return future.whenComplete(() {
      if (identical(_ensureInFlight, future)) _ensureInFlight = null;
    });
  }

  Future<void> _ensureTokenUpToDate() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !_canRegister(user)) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!doc.exists) {
        _pendingTokenUid = user.uid;
        debugPrint(
          'Push token not saved: profile document missing; '
          'will retry after profile load.',
        );
        return;
      }
      final stored = doc.data()?['fcmToken'] as String?;
      final current = await _messaging.getToken();
      final needed = shouldRegisterToken(
        currentUid: user.uid,
        registeredUid: _registeredUid,
        lastAttempt: _lastRegisterAttempt,
        now: DateTime.now(),
        storedToken: stored,
        currentToken: current,
        storedTokenKnown: true,
      );
      if (needed || _pendingTokenUid == user.uid) {
        await registerForCurrentUser(force: true);
      } else {
        _registeredUid = user.uid;
      }
    } catch (error) {
      debugPrint('Push token check failed: $error');
    }
  }

  /// Saves [token] on `users/{uid}`. Update-only: never creates a
  /// partial profile document. Returns whether the write succeeded.
  Future<bool> _saveToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      });
      debugPrint('FCM token saved for current user.');
      return true;
    } catch (error) {
      // e.g. profile doc missing or rules not published: without this
      // token the worker has nowhere to send pushes for this user.
      // Left pending; ensureTokenUpToDate retries after profile load.
      _pendingTokenUid = uid;
      if (_registeredUid == uid) _registeredUid = null;
      debugPrint(
        'Could not save FCM token (push will not reach '
        'this device): $error',
      );
      return false;
    }
  }

  /// Diagnostics for the Admin Notifications card: permission state,
  /// whether this device's token is actually saved on the profile
  /// document (and when), and the stored role/adminAuthorized values
  /// the worker's recipient query depends on. Never exposes the token.
  Future<PushDiagnostics> getDiagnostics() async {
    var permissionAllowed = false;
    try {
      final settings = await _messaging.getNotificationSettings();
      permissionAllowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      // Permission state unknown; reported as not allowed.
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return PushDiagnostics(
        permissionAllowed: permissionAllowed,
        tokenRegistered: false,
        profileFound: false,
        detail: 'Not logged in.',
      );
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!doc.exists) {
        return PushDiagnostics(
          permissionAllowed: permissionAllowed,
          tokenRegistered: false,
          profileFound: false,
          detail: 'Profile document not found in Firestore.',
        );
      }
      final data = doc.data() ?? const <String, dynamic>{};
      final stored = (data['fcmToken'] as String?)?.trim() ?? '';
      String? current;
      try {
        current = await _messaging.getToken();
      } catch (_) {
        current = null;
      }
      final updatedRaw = data['fcmTokenUpdatedAt'];
      return PushDiagnostics(
        permissionAllowed: permissionAllowed,
        tokenRegistered:
            stored.isNotEmpty &&
            (current == null || current.isEmpty || stored == current),
        profileFound: true,
        tokenUpdatedAt: updatedRaw is Timestamp ? updatedRaw.toDate() : null,
        storedRole: data['role'] as String?,
        adminAuthorized: data['adminAuthorized'] as bool?,
        detail: stored.isNotEmpty && current != null && stored != current
            ? 'Saved token is from another install/device. '
                  'Tap Test notification to refresh it.'
            : null,
      );
    } catch (error) {
      return PushDiagnostics(
        permissionAllowed: permissionAllowed,
        tokenRegistered: false,
        profileFound: false,
        detail: 'Could not read profile: $error',
      );
    }
  }

  /// Sends a self-only test push through the worker
  /// (`test_notification`: auth-verified, recipient is always the
  /// caller, any client-sent recipient is ignored server-side).
  /// Refreshes this device's token first so the test measures the
  /// real worker -> FCM -> device path. Push only; no in-app
  /// notification is created for the test.
  Future<PushTestResult> sendTestNotification() async {
    await registerForCurrentUser(force: true);
    final result = await _postNotify({'event': 'test_notification'});
    if (result == null) {
      return const PushTestResult(
        ok: false,
        message:
            'Could not reach the notification server. Check internet '
            'and that the worker is redeployed (v16).',
        reason: 'unreachable',
      );
    }
    final (status, body) = result;
    int count(String key) => (body[key] as num?)?.toInt() ?? 0;
    final sent = count('sent');
    final failed = count('failed') != 0 ? count('failed') : count('fcmFailed');
    final reason = body['reason'] as String?;
    final stage = body['stage'] as String?;
    final serverError = body['error'] as String?;
    final message = switch ((status, sent, reason)) {
      (200, > 0, _) =>
        'Test notification sent. It should appear on this phone '
            'within a few seconds.',
      (200, _, 'no_token_registered') =>
        'Server found no saved token for this account. Log in as '
            'Admin in this app version, allow notifications, then '
            'test again.',
      (200, _, 'fcm_failed') =>
        'Server tried but FCM rejected the push. The saved token '
            'may be stale — log out/in as Admin and test again.',
      (200, _, _) => 'Server answered but sent 0 notifications.',
      (400, _, _) =>
        'Server does not know the test event yet — redeploy the '
            'notifications worker (v16), then test again.',
      (401, _, _) || (403, _, _) =>
        'Server rejected this account (auth/profile check). '
            'Log in again as Admin and test.',
      _ =>
        'Server error (HTTP $status)'
            '${stage != null ? ' at $stage stage' : ''}'
            '${serverError != null ? ': $serverError' : ''}. '
            'Redeploy the notifications worker (v17), then test again.',
    };
    return PushTestResult(
      ok: status == 200 && sent > 0,
      message: message,
      recipients: count('recipients'),
      sent: sent,
      failed: failed,
      noToken: count('noToken'),
      reason: reason,
      stage: stage,
      adminRecipients: (body['adminRecipients'] as num?)?.toInt(),
      adminsWithToken: (body['adminsWithToken'] as num?)?.toInt(),
    );
  }

  /// Called before logout. The device FCM token is intentionally NOT
  /// deleted: Muhammad tests Admin/Citizen/Worker on one phone, and each
  /// account he logs into on that phone must keep receiving its pushes
  /// even while another role is signed in. Trade-off: on a shared phone a
  /// previously used account can still receive its pushes on this device
  /// until its token rotates or the app data is cleared.
  Future<void> unregisterCurrentUser() async {
    _registeredUid = null;
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }
    try {
      await _localNotifications.show(
        id: message.hashCode & 0x7fffffff,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            civicPulseNotificationChannelId,
            civicPulseNotificationChannelName,
            channelDescription: civicPulseNotificationChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/launcher_icon',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: jsonEncode(message.data),
      );
    } catch (error) {
      debugPrint('Could not show foreground notification: $error');
    }
  }

  void _openNotifications() {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    navigator.pushNamed('/notifications');
  }

  /// POSTs one event to the worker with the caller's Firebase ID
  /// token. Transient failures (network, timeout, HTTP 5xx) retry
  /// once; a 401 retries with a refreshed ID token. Returns the HTTP
  /// status and decoded JSON body (counts/reason), or null when the
  /// worker could not be reached at all. Never throws.
  Future<(int, Map<String, dynamic>)?> _postNotify(
    Map<String, dynamic> payload,
  ) async {
    final uri = notificationWorkerNotifyUri;
    final event = payload['event'];
    if (uri == null) {
      debugPrint('Push notify ($event) skipped: worker URL not configured.');
      return null;
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('Push notify ($event) skipped: no signed-in user.');
      return null;
    }

    var forceRefresh = false;
    for (var attempt = 1; attempt <= 2; attempt++) {
      try {
        final idToken = await user.getIdToken(attempt > 1 && forceRefresh);
        forceRefresh = false;
        if (idToken == null || idToken.isEmpty) {
          debugPrint('Push notify ($event) skipped: no ID token.');
          return null;
        }
        final response = await http
            .post(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $idToken',
              },
              body: jsonEncode(payload),
            )
            .timeout(Duration(seconds: attempt == 1 ? 10 : 6));

        Map<String, dynamic> body = const {};
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) body = decoded;
        } catch (_) {
          // Non-JSON body: status alone still tells the story.
        }

        if (response.statusCode == 200) {
          // Surface recipients/sent/failed/reason: sent=0 is exactly
          // how "admin has no saved token" or "no admin recipient
          // resolved" shows up instead of failing silently.
          debugPrint('Push notify ($event) OK: ${response.body}');
          return (response.statusCode, body);
        }

        debugPrint(
          'Push notify ($event) attempt $attempt failed: '
          'HTTP ${response.statusCode} ${response.body}',
        );
        final retryable =
            response.statusCode >= 500 || response.statusCode == 401;
        if (!retryable || attempt == 2) {
          return (response.statusCode, body);
        }
        forceRefresh = response.statusCode == 401;
      } catch (error) {
        debugPrint('Push notify ($event) attempt $attempt error: $error');
        if (attempt == 2) return null;
      }
      await Future<void>.delayed(const Duration(milliseconds: 800));
    }
    return null;
  }

  /// Asks the free worker to send pushes for [event].
  ///
  /// Report events pass [reportId]; account events pass [workerUid]
  /// (worker_approved/worker_rejected) or neither (worker_registered —
  /// the server derives the pending worker from the caller's token and
  /// the admin recipients from Firestore; client recipient lists are
  /// never trusted).
  ///
  /// Callers await this after a successful action. Awaiting matters: the
  /// old fire-and-forget call was dropped if the user closed the app
  /// right after submitting, and its HTTP response was never checked —
  /// which hid a worker that answered HTTP 500 to every push.
  /// Returns true only when the worker accepted the request.
  Future<bool> notifyEvent({
    required String event,
    String? reportId,
    String? recipientUid,
    String? workerUid,
  }) async {
    final result = await _postNotify({
      'event': event,
      if (reportId != null && reportId.trim().isNotEmpty)
        'reportId': reportId,
      // Only used by the worker for report_rejected, whose report
      // document is deleted; ignored otherwise.
      if (recipientUid != null && recipientUid.isNotEmpty)
        'recipientUid': recipientUid,
      // Names the subject worker for worker_approved/worker_rejected;
      // the server verifies the account state before sending.
      if (workerUid != null && workerUid.isNotEmpty) 'workerUid': workerUid,
    });
    return result != null && result.$1 == 200;
  }

  /// Non-blocking wrapper. Prefer awaiting [notifyEvent] after actions
  /// the user may immediately close the app after (report submit etc.);
  /// this remains for call sites that truly must not wait.
  void notifyEventInBackground({
    required String event,
    String? reportId,
    String? recipientUid,
    String? workerUid,
  }) {
    unawaited(
      notifyEvent(
        event: event,
        reportId: reportId,
        recipientUid: recipientUid,
        workerUid: workerUid,
      ),
    );
  }

  /// Maps a report status to the push event the worker understands.
  static String eventForStatus(String status) {
    switch (status) {
      case 'Submitted for verification':
        return 'work_submitted';
      case 'Resolved':
        return 'report_resolved';
      case 'Rejected':
        return 'report_rejected';
      default:
        return 'status_changed';
    }
  }

  @visibleForTesting
  String? get registeredUidForTesting => _registeredUid;

  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
  }
}
