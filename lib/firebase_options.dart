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
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'Firebase is not configured for this platform.',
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

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAkgGcWo6TTZQrTcTE5MdOZJoD-ZSTtdzo',
    appId: '1:808532067254:ios:8f175c99c2b72b496a3717',
    messagingSenderId: '808532067254',
    projectId: 'msyi-2026-1ebc7',
    storageBucket: 'msyi-2026-1ebc7.firebasestorage.app',
    iosBundleId: 'com.msyi.ios',
  );
}
