# QA-01 evidence and open verification

Date: 2026-12-05. Base: `main` at `4b668e4` (CORE/DATA/QUEUE/STATE/UI/QR merged).
Target: Android. Available device: Android 17 emulator `emulator-5554`; no physical Android device was connected or available to the owner. The controlled remote backend is Firebase project `dorak-7290d`, accessed with the existing dedicated development test account through `core01-smoke.local.json`. Do not commit that local credentials file.

**QA-01 is not accepted yet.** The physical QR scan and two visible-client demonstration have no recorded manual evidence. The legacy `_core01_smoke` integration test is failing because its create request is denied by the currently deployed Firestore rules. Independent review is also required by the TDD definition of done. Merging this evidence branch does not mark QA-01 accepted.

## Checks actually run

| Check | Result | Evidence / limit |
|---|---|---|
| `flutter pub get` | Pass | Dependencies resolved; no new package needed for QA-01. |
| `dart format --output=none --set-exit-if-changed .` | Pass after formatting three preexisting files | Formatter initially reported `lib/data/mock_data.dart`, `lib/screens/settings_screen.dart`, and `lib/theme.dart`. Their QA-01 changes are layout only. Final check: 65 files, zero changes. |
| `flutter analyze` | Pass | No issues. |
| `flutter test -r expanded` | Pass | 71 unit/widget tests. |
| `flutter test integration_test/two_client_sync_test.dart -d emulator-5554 --dart-define-from-file=core01-smoke.local.json` | Pass | Two independent Firebase app/auth/Firestore instances stayed subscribed through Join, Leave, rejoin, FIFO promotion, and Done; a second machine stayed unchanged. Both use the same dedicated Firebase test login and separate temporary member IDs. This is one test process, not two visible app installations. |
| `flutter test integration_test -d emulator-5554 --dart-define-from-file=core01-smoke.local.json` | Fail | `_core01_smoke` create returned `permission-denied`. The run then showed passing member identity, machine repository, transactional repository, Join, Leave, Done, and live UI integration tests. The emulator disconnected before the remaining tests and final summary. The profile form integration test passed during UI-03 verification on this code base; the new two-client test passed separately. Do not report the full integration directory as passing. |

The remote integration tests create unique `DATA02-*`, `QUEUE01-*`, `QUEUE02-*`, `QUEUE03-*`, `UI0102-*`, and `QA01-*` machine documents. Current development rules deny client deletes, so these fixtures remain in Firestore. An authorized project owner can remove them in Firebase Console after evidence review. Keep the catalog `DRK-*` documents.

## Requirement trace

| Requirement | Evidence | Status |
|---|---|---|
| R1 persistent storage | Server reads in repository tests; local identity and form storage tests | Automated evidence pass; actual app process restart demo pending. |
| R2 Provider state | Provider/widget tests and live UI integration test | Pass. |
| R3 API/network call | Server Firestore read/write and two Firebase clients synchronized | Automated evidence pass; instructor must confirm Firestore meets the course API/network criterion. |
| R4 forms, validation, feedback | Profile widget tests, Android storage test, command failure tests | Pass. |
| R5 device feature | QR parser/widget tests and Android build | Physical Android camera scan pending. |

## Scenario trace (T01–T26)

| IDs | Evidence | Status |
|---|---|---|
| T01–T04 | `test/domain/join_queue_test.dart`, `integration_test/queue_join_test.dart` | Pass. |
| T05 | `test/domain/leave_queue_test.dart`, `integration_test/queue_leave_test.dart` | Pass. |
| T06–T08 | `test/domain/done_queue_test.dart`, `integration_test/queue_done_test.dart` | Pass. |
| T09 | Concurrent Join in `integration_test/queue_join_test.dart` | Pass. |
| T10–T11 | Concurrent and stale Done in `integration_test/queue_done_test.dart` | Pass. |
| T12 | Stale Leave in `test/domain/leave_queue_test.dart` and `integration_test/queue_leave_test.dart` | Pass. |
| T13 | Server persistence and `integration_test/member_identity_persistence_test.dart` reload storage | Partial: app process restart with queue and ID still needs manual evidence. |
| T14 | `integration_test/two_client_sync_test.dart` continuous streams on two independent Firebase app instances | Automated pass; two visible app clients demo pending. |
| T15 | Physical QR to matching detail once | Pending physical device. |
| T16 | `test/screens/scan_screen_test.dart` malformed/unknown feedback | Widget pass; device demonstration pending. |
| T17 | `test/screens/scan_screen_test.dart` simulated denied permission | Widget pass; actual device permission path pending. |
| T18 | `test/screens/profile_screen_test.dart` blank/overlong names | Pass. |
| T19 | `test/screens/profile_screen_test.dart`, `integration_test/profile_form_persistence_test.dart` | Stored and reloaded on emulator; process restart demonstration pending. |
| T20–T21 | `test/screens/live_screens_test.dart`, provider tests | Pass. |
| T22 | `test/domain/wait_estimator_test.dart` | Pass. |
| T23 | `test/screens/live_screens_test.dart` filter | Pass. |
| T24 | `test/providers/machine_providers_test.dart` subscription disposal | Pass. |
| T25 | `test/models/machine_test.dart` serialization | Pass. |
| T26 | `integration_test/two_client_sync_test.dart` second machine unchanged | Pass. |

## Manual evidence still required

1. **Firebase rule check:** In Firebase Console, review the deployed Firestore rules. Restore the narrow authenticated `_core01_smoke/{documentId}` get/create/delete match from `firestore.core01-smoke.rules.example` while retaining the existing `machines` match. Never make either collection public. Publish the merged rules, then rerun `flutter test integration_test/firebase_smoke_test.dart -d emulator-5554 --dart-define-from-file=core01-smoke.local.json` and record its result. The local rules example has an uncommitted user edit; QA-01 does not change it.
2. **Two visible clients:** Launch the signed-in app on two separate emulators or devices with separate app storage and member IDs. Use a fresh free development machine. Verify both see the same machine, A joins and both show A, B joins and both show B waiting with the estimate, B leaves/rejoins, A presses Done and both show B promoted, then B presses Done and both show free. Restart one app and confirm the same queue and local ID. Record device/emulator IDs, app commit, machine ID, timestamps, screenshots/video, and pass/fail for each transition.
3. **Physical QR:** Ask a teammate/tester with a real Android phone to run the signed-in development app. Present an externally generated `dorak:machine:<existingMachineId>` QR, confirm the matching detail opens exactly once, then scan malformed and unknown codes and deny camera permission. Record phone model/Android version, app commit, payloads, screenshots/video, and observed feedback. An emulator or widget callback does not satisfy T15/T17.
4. **Course and review:** Confirm with the instructor that Firestore meets R3. Have another team member review code and this evidence. Record the review and final PR merge before marking QA-01 accepted.

The emulator was no longer detected after the long integration run. Relaunching the configured AVD did not restore a connected Android target during this QA pass. Re-run the integration directory after the smoke rule is repaired and the emulator is available.

The two-client test uses independent Firebase SDK clients inside one emulator test process. It is useful regression evidence but does not replace the two visible-client phase demonstration. The physical QR test remains impossible in this workspace without a real Android device.
