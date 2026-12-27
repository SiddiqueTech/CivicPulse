import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

/// Initializes Firebase for widget tests without contacting production.
///
/// Uses Firebase's own host-API mock ([setupFirebaseCoreMocks]). Its
/// `initializeCore()` reports a pre-existing "[DEFAULT]" app carrying dummy,
/// non-production values, so [Firebase.initializeApp] is called without
/// options: it initializes core against the mock and reuses that app.
/// `FirebaseAuth.instance` then resolves with a `currentUser` of `null`.
///
/// No real project credentials are used and no network calls are made.
///
/// Call once per test file from `setUpAll`, before any widget that reads
/// `FirebaseAuth.instance` is constructed.
Future<void> initializeTestFirebase() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  await Firebase.initializeApp();
}
