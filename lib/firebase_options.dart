import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static bool get isSupportedPlatform =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for $defaultTargetPlatform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCwrtmqnk1wK_qD3wR2GZEaaCO0NACUiao',
    appId: '1:365817162841:web:422e1ee7e06a9239a85548',
    messagingSenderId: '365817162841',
    projectId: 'automanager-cd129',
    authDomain: 'automanager-cd129.firebaseapp.com',
    storageBucket: 'automanager-cd129.firebasestorage.app',
    measurementId: 'G-Y88MBPDPQN',
  );

  // Uses the shared Firebase project configuration; replace appId with
  // platform-specific IDs if native apps are later registered via FlutterFire CLI.
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCwrtmqnk1wK_qD3wR2GZEaaCO0NACUiao',
    appId: '1:365817162841:web:422e1ee7e06a9239a85548',
    messagingSenderId: '365817162841',
    projectId: 'automanager-cd129',
    authDomain: 'automanager-cd129.firebaseapp.com',
    storageBucket: 'automanager-cd129.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCwrtmqnk1wK_qD3wR2GZEaaCO0NACUiao',
    appId: '1:365817162841:web:422e1ee7e06a9239a85548',
    messagingSenderId: '365817162841',
    projectId: 'automanager-cd129',
    authDomain: 'automanager-cd129.firebaseapp.com',
    storageBucket: 'automanager-cd129.firebasestorage.app',
    iosBundleId: 'com.example.autoDealerManager',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCwrtmqnk1wK_qD3wR2GZEaaCO0NACUiao',
    appId: '1:365817162841:web:422e1ee7e06a9239a85548',
    messagingSenderId: '365817162841',
    projectId: 'automanager-cd129',
    authDomain: 'automanager-cd129.firebaseapp.com',
    storageBucket: 'automanager-cd129.firebasestorage.app',
    iosBundleId: 'com.example.autoDealerManager',
  );
}
