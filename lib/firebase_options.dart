// File generated manually based on Firebase project settings.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC9mBudlR1wDPUNbO3lfVCnxM5F6mX-VKg',
    appId: '1:153038205234:web:044a2498b10085f0f8a72b',
    messagingSenderId: '153038205234',
    projectId: 'womensafetyapp-e337a',
    authDomain: 'womensafetyapp-e337a.firebaseapp.com',
    storageBucket: 'womensafetyapp-e337a.firebasestorage.app',
    measurementId: 'G-5C7XY5FQJE',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCMVl_GWdWs20Iu4BLQlI_pFVegZK7wrwY',
    appId: '1:153038205234:android:1f7c57c26d4842b2f8a72b',
    messagingSenderId: '153038205234',
    projectId: 'womensafetyapp-e337a',
    storageBucket: 'womensafetyapp-e337a.firebasestorage.app',
  );
}
