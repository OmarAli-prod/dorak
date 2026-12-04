# Dorak

Flutter Android prototype. The current screens still use Phase 1 mock machine
data. CORE-01 prepares Firebase initialization; later tickets connect the
screens through repositories and Provider.

## Firebase setup for our two-person team

The shared Firebase project is `dorak-7290d`. Its registered Android package
name is `com.dorak.zc`, matching `applicationId` in
`android/app/build.gradle.kts`. The Firebase app settings are in
`lib/firebase_options.dart`. Both teammates use the same committed settings;
no local JSON file or Dart defines are needed. Flutter passes these settings
to Firebase at startup. The Google services Gradle plugin shown in Firebase's
native Android instructions is not used by this Flutter setup.

1. Give both teammates access to the Firebase project in the
   [Firebase console](https://console.firebase.google.com/). Enable its default
   Cloud Firestore database if it is not already enabled.
2. Run `flutter pub get`, then `flutter run` on an Android device or emulator.
   The app shows a setup error if Firebase initialization fails.
3. If the Firebase Android app or project changes, refresh
   `lib/firebase_options.dart` with the new registration values. Firebase's
   [FlutterFire CLI](https://firebase.google.com/docs/flutter/setup) is the
   recommended way to generate platform options for additional platforms.

CORE-01's remote smoke test creates one document in `_core01_smoke`, reads it
from the server, then deletes it. Run it only against a controlled development
project where your Firestore rules permit those operations:

```bash
flutter test integration_test/firebase_smoke_test.dart
```

The test needs a running Android emulator or device and a network connection.
Record the project ID, device, result and date as ticket evidence. Do not deploy
publicly writable Firestore rules. The temporary member identity planned for
Phase 2 is not authentication or a security boundary; agree on a controlled
test access method before enabling client writes to a real project.

Local checks:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```
