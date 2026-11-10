import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'Firebase is not configured for Web.',
      );
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Firebase is only configured for Android.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA1q9MCGclrg5vzPOwPoglOArVR5dFmLKY',
    appId: '1:808532067254:android:72a49a6424bb4b706a3717',
    messagingSenderId: '808532067254',
    projectId: 'msyi-2026-1ebc7',
    storageBucket: 'msyi-2026-1ebc7.firebasestorage.app',
  );
}
