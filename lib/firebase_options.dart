import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC5x-p8uvjx54SdpZi60mrRRRXF_rinBdk',
    appId: '1:386886142947:android:2a73ea1695ca9d4cabaed6',
    messagingSenderId: '386886142947',
    projectId: 'civicpulse-6b316',
    storageBucket: 'civicpulse-6b316.firebasestorage.app',
  );
}
