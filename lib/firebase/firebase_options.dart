import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const String projectId = 'sunseat-9f5a9';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCHKRMgYjgZO5-Rw2h33xdIgbdUkor5Hwg',
    appId: '1:856413057602:web:4cc20081729faa496fb3db',
    messagingSenderId: '856413057602',
    projectId: 'sunseat-9f5a9',
    authDomain: 'sunseat-9f5a9.firebaseapp.com',
    storageBucket: 'sunseat-9f5a9.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDQrOdFo3javmFbaeoj3-zpOQMyCy8hj0Q',
    appId: '1:856413057602:android:eb62c5c0df34c3706fb3db',
    messagingSenderId: '856413057602',
    projectId: 'sunseat-9f5a9',
    storageBucket: 'sunseat-9f5a9.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCHKRMgYjgZO5-Rw2h33xdIgbdUkor5Hwg',
    appId: '1:856413057602:web:4cc20081729faa496fb3db',
    messagingSenderId: '856413057602',
    projectId: 'sunseat-9f5a9',
    storageBucket: 'sunseat-9f5a9.firebasestorage.app',
    iosBundleId: 'com.dill.app',
  );
}
