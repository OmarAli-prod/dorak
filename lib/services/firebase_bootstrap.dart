import 'package:firebase_core/firebase_core.dart';

/// Values come from the registered Android app in the Firebase console.
/// Keeping them in Dart defines lets the project build before a Firebase
/// project has been created, without checking in teammate-specific settings.
final class FirebaseBootstrap {
  const FirebaseBootstrap._();

  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static FirebaseOptions options({
    required String apiKey,
    required String appId,
    required String messagingSenderId,
    required String projectId,
  }) {
    final values = [apiKey, appId, messagingSenderId, projectId];
    if (values.any((value) => value.trim().isEmpty)) {
      throw const FormatException('Firebase Android configuration is missing');
    }
    return FirebaseOptions(
      apiKey: apiKey.trim(),
      appId: appId.trim(),
      messagingSenderId: messagingSenderId.trim(),
      projectId: projectId.trim(),
    );
  }

  static Future<FirebaseApp> initialize() => Firebase.initializeApp(
    options: options(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: messagingSenderId,
      projectId: projectId,
    ),
  );
}
