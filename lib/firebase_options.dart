import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase app settings for Dorak's registered Android application.
/// These are app identifiers, not Firestore access credentials.
final class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform => switch (defaultTargetPlatform) {
    TargetPlatform.android => android,
    _ => throw UnsupportedError('Firebase is configured for Android only'),
  };

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC1Ue0GE8OPEVK7fQWY5RCjWsVh37sh0Nk',
    appId: '1:526087698522:android:2e625589d203c4bc0b0063',
    messagingSenderId: '526087698522',
    projectId: 'dorak-7290d',
    storageBucket: 'dorak-7290d.firebasestorage.app',
  );
}
