import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    return android;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDAwqMDZbaiYnMXAIBl7XflQFFRuwXoEKA',
    appId: '1:676826189986:android:3f2051e65af8d551cac7fb',
    messagingSenderId: '676826189986',
    projectId: 'bantay-ac990',
    storageBucket: 'bantay-ac990.firebasestorage.app',
  );
}