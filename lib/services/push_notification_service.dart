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

/// Free push notifications for CivicPulse (FCM + free Cloudflare Worker).
///
/// Responsibilities:
/// * request notification permission after login and save the device FCM
///   token on the signed-in user's own profile (`users/{uid}.fcmToken`),
/// * show foreground pushes as local notifications,
/// * ask the free worker to send a push after successful app actions
///   (fire-and-forget, never blocks or slows the main action).
class PushNotificationService {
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

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Sets up local notifications, FCM listeners and token registration.
  /// Safe to call once from `main()`; failures never crash app startup.
  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    _initialized = true;

    try {
      FirebaseMessaging.onBackgroundMessage(civicPulseBackgroundMessageHandler);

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

      _tokenSubscription = _messaging.onTokenRefresh.listen((token) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) unawaited(_saveToken(uid, token));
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
      debugPrint('Push notification setup skipped: $error');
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

  /// Requests permission (gracefully) and saves this device's FCM token on
  /// the current user's profile so the free worker can reach this device.
  Future<void> registerForCurrentUser() async {
    if (kIsWeb) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !_canRegister(user)) return;

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final allowed =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) {
        debugPrint('Notification permission not granted; push disabled.');
        return;
      }

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) return;
      await _saveToken(user.uid, token);
      _registeredUid = user.uid;
    } catch (error) {
      debugPrint('Could not register for push notifications: $error');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    try {
      // Update only: never create a partial profile document here. The
      // existing rules already allow users to update their own
      // non-protected profile fields, which includes fcmToken.
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      debugPrint('Could not save FCM token: $error');
    }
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

  /// Asks the free worker to send pushes for [event] about [reportId].
  ///
  /// Fire-and-forget by design: callers use [notifyEventInBackground] after
  /// a successful action and never wait for this. If the worker URL is not
  /// configured yet, this quietly does nothing and in-app notifications
  /// keep working as before.
  Future<void> notifyEvent({
    required String event,
    required String reportId,
    String? recipientUid,
  }) async {
    final uri = notificationWorkerNotifyUri;
    if (uri == null || reportId.trim().isEmpty) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final idToken = await user.getIdToken();
      if (idToken == null || idToken.isEmpty) return;
      await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'event': event,
              'reportId': reportId,
              // Only used by the worker for report_rejected, whose report
              // document is deleted; ignored for every other event.
              if (recipientUid != null && recipientUid.isNotEmpty)
                'recipientUid': recipientUid,
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      // Push is best-effort; the underlying action already succeeded.
      debugPrint('Push notify ($event) skipped: $error');
    }
  }

  /// Non-blocking wrapper used after successful actions.
  void notifyEventInBackground({
    required String event,
    required String reportId,
    String? recipientUid,
  }) {
    unawaited(
      notifyEvent(event: event, reportId: reportId, recipientUid: recipientUid),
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
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    await _openedSubscription?.cancel();
  }
}
