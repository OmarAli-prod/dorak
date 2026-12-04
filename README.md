# Dorak

Flutter Android prototype. The current screens still use Phase 1 mock machine
data. CORE-01 prepares Firebase initialization; later tickets connect the
screens through repositories and Provider.

## Firebase setup for our two-person team

1. Create **one shared development Firebase project** in the
   [Firebase console](https://console.firebase.google.com/). Register an Android
   app with package name `com.dorak.dorak` (the `applicationId` in
   `android/app/build.gradle.kts`). Enable the default Cloud Firestore database.
2. Download that Android app's `google-services.json` from Firebase project
   settings. Copy `firebase.example.json` to `firebase.local.json` and fill in:

   | Dart define | Value in `google-services.json` |
   |---|---|
   | `FIREBASE_API_KEY` | `client[0].api_key[0].current_key` |
   | `FIREBASE_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
   | `FIREBASE_MESSAGING_SENDER_ID` | `project_info.project_number` |
   | `FIREBASE_PROJECT_ID` | `project_info.project_id` |

   Use the client entry whose Android package name is `com.dorak.dorak`.
   Share the Firebase project and config values with the other teammate using
   your agreed channel. Each teammate keeps their own `firebase.local.json`;
   it is ignored by Git. No `google-services.json` or Gradle plugin is needed
   by this implementation because Flutter passes explicit `FirebaseOptions`
   during initialization.
3. Run `flutter pub get`, then
   `flutter run --dart-define-from-file=firebase.local.json` on Android. If
   configuration is missing or initialization fails, the app shows a setup
   error rather than opening the mock dashboard.

CORE-01's remote smoke test creates one document in `_core01_smoke`, reads it
from the server, then deletes it. Run it only against a controlled development
project where your Firestore rules permit those operations:

```bash
flutter test integration_test/firebase_smoke_test.dart \
  --dart-define-from-file=firebase.local.json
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
