import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDrOYN83CAr0QcAe2oEZTVeCN7owWP6c1E',
    appId: '1:523463840773:android:8194e1de4f5815e767786c',
    messagingSenderId: '523463840773',
    projectId: 'shopyiapp',
    storageBucket: 'shopyiapp.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDrOYN83CAr0QcAe2oEZTVeCN7owWP6c1E',
    appId: '1:523463840773:android:8194e1de4f5815e767786c',
    messagingSenderId: '523463840773',
    projectId: 'shopyiapp',
    storageBucket: 'shopyiapp.firebasestorage.app',
  );
}
