import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/local_storage_service.dart';
import 'services/push_notification_service.dart';
import 'theme/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize local storage for settings (theme preferences)
  await LocalStorageService.instance.init();

  // Initialize theme
  await ThemeController.initialize();

  // Initialize the auth service. This is awaited so Firebase Auth is bound to
  // the restored session (published by Firebase.initializeApp above) before
  // runApp: the first frame is what evaluates the startup route, and it must
  // never run against a not-yet-restored FirebaseAuth.currentUser.
  await authService.init();

  // Free push notifications (FCM). Never blocks startup or login;
  // permission/token registration happens for signed-in users.
  await PushNotificationService.instance.initialize();

  runApp(const CivicPulseApp());
}
