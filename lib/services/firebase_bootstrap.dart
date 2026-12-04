import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

final class FirebaseBootstrap {
  const FirebaseBootstrap._();

  static Future<FirebaseApp> initialize() =>
      Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}
