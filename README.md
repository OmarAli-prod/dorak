# Dorak

QA-01 check results, scenario trace, and remaining manual evidence are in
[`docs/QA-01-evidence.md`](docs/QA-01-evidence.md). QA-01 remains open until
the physical QR scan, two visible-client demonstration, and failing smoke-rule
check are resolved.

Flutter Android prototype. The dashboard and machine detail screens use live
repository streams through Provider. The scan tab uses the camera and resolves
machine QR codes through the same repository. The profile uses the local
temporary member identity and name form.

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

## CORE-01 remote Firestore smoke test

This test uses a dedicated Firebase Authentication account only inside
`integration_test/`. It does not add app login or roles. Set it up once:

1. In the Firebase console, open **Security > Authentication > Sign-in method**.
   Enable **Email/Password**. In **Users**, add one dedicated test user with a
   strong password and copy its **UID**. Do not use a personal account.
2. In **Databases & Storage > Firestore > Rules**, if the database still has
   only its default deny-all rule, replace it with
   `firestore.core01-smoke.rules.example`, substituting that test user's UID
   for `REPLACE_WITH_TEST_USER_UID`, then click **Publish**. This permits that
   one account to use only `_core01_smoke`; all other paths remain denied. If
   you already have additional rules, review and merge this rule instead of
   replacing them. Do not publish a rule that allows unauthenticated writes.
3. Copy `core01-smoke.example.json` to `core01-smoke.local.json` and enter the
   test user's email and password. The local file is ignored by Git. Never put
   its password in a commit, issue, or chat message.

The smoke test creates one document in `_core01_smoke`, reads it from the
server, then deletes it and signs out:

```bash
flutter test integration_test/firebase_smoke_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

Use the actual device ID from `flutter devices` if it differs. The test needs
an Android device or emulator and network access. Record the project ID,
device, result and date as ticket evidence. The rule does not grant access to
the future `machines` collection; later data tickets need their own reviewed
rules. Remove the test account and its rule when this smoke test is no longer
needed.

### CORE-01 verification — 2026-12-04

- Android emulator `emulator-5554` (Android 17, API 37): `flutter run` built and
  installed the app; the dashboard opened after Firebase initialization.
- Against project `dorak-7290d`, the Android smoke test passed: the dedicated
  account created a document, read it with `Source.server`, deleted it, signed
  out, and received `permission-denied` on an unauthenticated server read.
- `flutter analyze` reported no issues and `flutter test` passed all three
  local tests. The live rule text has not been independently audited; this test
  verifies the smoke collection's observed behavior only.

## CORE-03 temporary member identity

`MemberIdentityService` saves a generated member ID and an optional validated
display name in Android app storage. It is a development identity, not login
or authorization. The profile form edits this identity through `MemberProvider`.

Run the Android storage test with
`flutter test integration_test/member_identity_persistence_test.dart -d emulator-5554`.
For a process restart and fresh-install check, run
`flutter run -t tool/core03_identity_probe.dart -d emulator-5554`, note the ID
shown on screen, force-stop and relaunch Dorak, and check that it is unchanged.
Then uninstall and reinstall Dorak on the emulator and check that the new ID
differs. Uninstalling clears Dorak's local data. Restore the normal app with
`flutter run -t lib/main.dart -d emulator-5554`.

On 2026-12-04, the Android storage test passed on `emulator-5554` (Android 17,
API 37). The probe showed the same ID after force-stop and relaunch, and a
different ID after uninstall and reinstall.

Local checks:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## DATA-01 machine repository

`FirestoreMachineRepository` reads and watches `machines` documents. Empty
collections return an empty list; a missing document returns `null`; Firestore
read and permission failures remain errors for a future Provider to display.
`seedMissingMachines()` creates ten free catalog machines with transactions and
preserves any existing documents and queue state. It is deliberately not called
on normal app startup, since only an authorized development account should seed.

For another Firebase project, review and merge
`firestore.data01.rules.example` into the existing rules, using a dedicated
test user's UID. Keep existing rules when merging. Then run:

```bash
flutter test integration_test/machine_repository_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

The test creates missing `DRK-01` through `DRK-10` documents in the shared
Firebase project and leaves them there. Verify in the Firebase console that at
least five documents exist, each with `occupant: null`, `waiting: []`, and a
server `updatedAt` timestamp. Existing machine documents are retained. The
dashboard and machine detail screens now consume live Provider state.

### DATA-01 verification — 2026-12-04

The Android integration test passed on `emulator-5554` against `dorak-7290d`
after the dedicated test account was granted machine access. It verified seed,
server reads, missing-document reads, and collection/document streams.
`flutter analyze` found no issues and all 17 local tests passed.

## DATA-02 transactional machine updates

`FirestoreQueueRepository.updateMachine` runs a synchronous, side-effect-free
machine transition in a Firestore transaction. Firestore may rerun the callback
on conflict. Callers must generate IDs and capture command values before calling
it; they must not navigate, notify listeners, or mutate external state inside
it. The repository rejects missing machines and cross-document changes, and
writes `updatedAt` using a server timestamp. Join, Leave, and Done transitions
belong to their own queue tickets.

The Android integration test uses the dedicated test account and the same
`machines` rule as DATA-01:

```bash
flutter test integration_test/queue_repository_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

It creates a uniquely named `DATA02-*` test machine in the shared Firebase
project, checks two simultaneous transactional updates against a server read,
and leaves that document in place because the development rule denies deletes.
These test documents can be removed later by an authorized project owner in the
Firebase console. No additional Firebase rule is needed if DATA-01's rule is
still published.

### DATA-02 verification — 2026-12-04

On Android emulator `emulator-5554`, the DATA-02 integration test passed against
`dorak-7290d`: two concurrent transactions both persisted, a server read saw
the combined result and server `updatedAt`, and a missing machine was rejected.
`flutter analyze` found no issues and all 21 local tests passed. The test
account's current rule was sufficient; no Firebase Console change was needed.

## QUEUE-01 Join

`JoinQueue` uses the DATA-02 transaction repository. A valid member joining a
free machine becomes its occupant with a stable turn ID. A valid member joining
an occupied machine is appended to the waiting list with a stable entry ID.
Joining twice on the same machine returns `alreadyJoined` without changing the
queue. The identity must include a valid saved display name. Command IDs and
timestamps are generated before the Firestore transaction callback, which may
run again when another client writes the same document. Join does not add UI or
Phase 3 authentication.

Run the remote Android test with the dedicated account and the published
DATA-01 machine rule:

```bash
flutter test integration_test/queue_join_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

The test creates a unique `QUEUE01-*` machine document and leaves it in the
shared Firebase project because the development rule denies deletes. An
authorized project owner may remove those test documents in the Firebase
console later. No new Firebase rule is needed for this ticket.

### QUEUE-01 verification — 2026-12-05

On `emulator-5554` against `dorak-7290d`, the Android test passed: free Join
assigned the occupant; two concurrent different members were both preserved;
occupant and waiter duplicates left the queue unchanged; and simultaneous
joins by one member produced exactly one entry and one `alreadyJoined` result.
`flutter analyze` found no issues and all 26 local tests passed.

## QUEUE-02 Leave

`LeaveQueue` removes a waiting entry only when both its member ID and entry ID
match the current machine document. It preserves the occupant and the order of
remaining waiters. An occupant or absent member receives `notWaiting`; an old
or wrong entry ID receives `staleEntry`. The DATA-02 transaction prevents a
replayed or concurrent Leave from removing a later entry.

Run the Android test with the same dedicated account and published `machines`
rule used for DATA-01:

```bash
flutter test integration_test/queue_leave_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

The test leaves a uniquely named `QUEUE02-*` document in the development
Firebase project because the test rule denies deletes. An authorized project
owner may remove it later in the Firebase console. No new Firebase rule is
needed for QUEUE-02.

### QUEUE-02 verification — 2026-12-05

On `emulator-5554` against `dorak-7290d`, the Android test passed: removing a
waiter preserved order and the occupant; an old Leave after rejoin was rejected;
and two concurrent Leaves of one entry produced one success and one rejection.
`flutter analyze` found no issues and all 31 local tests passed.

## QUEUE-03 Done

`DoneQueue` completes a turn only when both member ID and turn ID match the
current occupant. It immediately promotes the first waiter with a new turn ID,
or frees the machine when nobody is waiting. The new ID and time are fixed
before the retried Firestore transaction callback. Repeated and stale Done
commands are rejected without changing a later turn.

Run the Android test with the existing dedicated account and `machines` rule:

```bash
flutter test integration_test/queue_done_test.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

The test leaves one unique `QUEUE03-*` document in the development Firebase
project because the test rule denies deletes. An authorized project owner may
remove it later in the Firebase console. No new Firebase rule is needed.

### QUEUE-03 verification — 2026-12-05

On `emulator-5554` against `dorak-7290d`, the Android test passed: concurrent
Done calls promoted one waiter, later turns followed FIFO order, an old Done
could not complete a new turn of the same member, and the last Done freed the
machine. `flutter analyze` found no issues and all 37 local tests passed.

## QUEUE-04 wait estimation

`estimateWaitSeconds` is the Phase 2 pure calculation for a machine snapshot.
A free machine or its current occupant has zero wait. For a waiting member,
wait is `(1 + members ahead) × turnDurationSeconds`; a prospective member is
behind every current waiter. The estimate deliberately ignores elapsed turn
time and should be recalculated for each new repository snapshot. UI-01 and
UI-02 now use it in the live dashboard and detail screens.

### QUEUE-04 verification — 2026-12-05

`flutter analyze` found no issues and all 38 local tests passed. Tests cover
free, occupied, queued and prospective states, changed turn duration, queue
updates, and the specified 300-second turn with two ahead yielding 900 seconds.
This ticket uses no Firebase calls or configuration.

After merging the QUEUE-03 branch into QUEUE-04, `flutter analyze` found no
issues and all 44 local tests passed on the combined tree.

## STATE-01 Provider state

`AppProviders` registers the machine and queue repositories and a lazy
`MachineListProvider` at app root. The list provider exposes loading, ready,
empty and error states from the repository stream. UI-02 can create a
`MachineDetailProvider` for a machine ID using the provided repositories. It
exposes the same read states plus pending, success and failure feedback for
Join, Leave and Done. Commands use the existing domain services and wait for
the Firestore stream to deliver authoritative queue state. Both providers
cancel subscriptions on retry, machine change or disposal; detail commands
ignore completion feedback after a machine change.

Provider 6.1.5+1 is now a direct dependency. The normal app has no Firebase
sign-in; the current development `machines` rule only allows the dedicated
test account. Live-screen verification runs with that account. Do not publish
unauthenticated write rules to make normal startup work.

### STATE-01 verification — 2026-12-05

`flutter analyze` found no issues and all 49 local tests passed. Provider tests
cover stream updates, empty/error/retry states, listener notifications,
subscription cancellation, repeated-command guards, typed failures, and stale
command completion after changing machines. No Firebase Console change was
needed to verify this ticket.

## UI-01 and UI-02 live screens

The dashboard now renders repository machines through `MachineListProvider`.
It shows loading, empty, error and retry states, live status counts, queue
counts and Phase 2 wait estimates. Muscle-group and favourite filters operate
only on the current list snapshot. Tapping a machine opens a detail screen that
subscribes by ID through `MachineDetailProvider`; missing documents and read
errors have retry and back actions. The detail shows the occupant, ordered
waiters, own queue position and appropriate Join, Leave or Done button. Pending
commands disable repeated taps, failures show feedback, and the Firestore stream
updates the screen after a successful command. If the local member has no
saved display name, Join asks for one and stores it through `MemberProvider`.

For a manual Android walkthrough using the existing dedicated test account:

```bash
flutter run -t tool/ui_live_probe.dart -d emulator-5554 \
  --dart-define-from-file=core01-smoke.local.json
```

Use a machine intended for development testing. Confirm the dashboard loads,
filter by muscle group, open the machine, Join, then Leave or Done as appropriate.
The probe is development-only; it does not add a user login flow or roles.
Normal `lib/main.dart` startup signs in anonymously (Firebase Auth Anonymous
provider enabled on 2026-12-09). Deployed rules let any signed-in client read
`machines` and update only `occupant`, `waiting` and `updatedAt`; create stays
with the dedicated test account and delete is denied. Anyone holding the app's
public API key can sign in anonymously, so treat queue data as untrusted until
real accounts are added. Never allow unauthenticated writes.

For QR-01 manual verification, use a physical Android device with the same
development account and grant camera access. Display an externally generated
QR code containing `dorak:machine:DRK-01` (or another existing machine ID) and
confirm the matching detail page opens once. Also scan a malformed payload and
an unknown machine ID, then deny camera access and confirm the app shows an
error while manual code entry still works. The app does not generate QR codes.

For UI-03, open Profile, enter a blank name and a name over 40 characters to
check inline validation, then save a valid name with surrounding spaces. The
trimmed name should appear on the profile and remain after an app restart.
Profile data uses local app storage and needs no Firebase Console change.

### UI-01/UI-02 verification — 2026-12-05

`flutter analyze` found no issues and all 56 local tests passed. Widget tests
cover live dashboard states and filtering, wait/count display, detail action
selection, pending taps, failures, missing machines, name entry and narrow
layout. The Android integration test passed against `dorak-7290d` on
`emulator-5554`: the signed-in dashboard stream saw a new test machine, and
Join and Done from the detail screen persisted in Firestore. The test left a
unique `UI0102-*` machine document because the development rule denies deletes.
No Firebase Console change was needed for this verification.

## Wait countdown and push alerts

### Wait countdown

Wait estimates count the current turn down from `occupant.startedAt`. The
queue transaction stamps that field with Firestore server time whenever a new
turn starts (`FirestoreMachineTransactionStore`), so a phone with a wrong
clock cannot skew anyone else's estimate. Each reader still compares against
its own clock: the elapsed time is clamped to the turn length, and a turn
running over its slot counts as one more minute, so a busy machine never shows
"No wait". Screens refresh the countdown every 15 seconds (`LiveClock`).

### Push alerts

While Dorak is open, `TurnWatcher` shows "It's your turn" and "You're next"
notices in the app. When the app is closed, the `queueAlerts` Cloud Function
(`functions/index.js`) sends the same alerts to the phone:

1. The app saves this install's FCM token at `pushTokens/{auth uid}` with the
   member ID and the Turn alerts / Queue updates switches. It asks for the
   Android 13+ notification permission the first time the member joins a line.
2. On every `machines/{id}` update, the function compares the queue before and
   after and notifies each member who moved up or whose turn started. Their own
   joins, leaves and finishes stay silent. Tokens FCM reports as gone are
   deleted.

The function is not deployed yet. Steps for a project owner:

1. Switch the Firebase project to the **Blaze** plan. Cloud Functions require
   it; this function's traffic stays well inside the free monthly quota.
2. Merge `firestore.push.rules.example` into the deployed Firestore rules and
   publish them. Without that rule, token saves fail and the app silently
   falls back to in-app alerts only.
3. Deploy:

   ```bash
   npm install -g firebase-tools
   firebase login
   cd functions && npm install && npm test && cd ..
   firebase deploy --only functions
   ```

   The function deploys to `us-central1`. If the Firestore database is in a
   different region, set `region` in the `onDocumentUpdated` options to match.

4. Test on a real phone: join a line, close the app, then have a second device
   tap "I'm done" on the machine ahead of you.

Known limit: member IDs are visible in machine documents, so an install could
register its token under someone else's member ID and receive their queue
alerts. That only reveals queue positions anyone can already read. Binding
member IDs to accounts removes it once real sign-in exists.

## Claims, out-of-order reports, stickers and shortcuts

**No-shows.** When "I'm done" hands a machine to the next member, the turn
arrives unclaimed (`occupant.claimed: false`). That member has two minutes
(`claimWindow` in `lib/domain/claim_turn.dart`) to tap "I'm here"; claiming
restarts the turn clock from server time. After the window, only the next
person in line can take the turn, and the no-show loses their place. Turns
started on a free machine or taken from a no-show start claimed. Older
documents without the field read as claimed.

**Out of order.** Any member can report a machine broken from its page, and
anyone can mark it working again. Joining is blocked while it is flagged;
people already in line keep their places. The field is written only when set
and deleted when cleared, so ordinary queue writes still pass the current
rules, but reports need `firestore.queue.rules.example` merged into the
deployed rules first. Until then a report fails with "Service is
unavailable".

**Stickers from the phone camera.** The Android app opens any `dorak:` link,
so a sticker encoding `dorak:machine:DRK-05` opens that machine when a camera
app offers to open the link. Camera apps differ in whether they offer custom
schemes; test with the cameras your members use. An https sticker link
(e.g. `https://<gym domain>/m/DRK-05`) works everywhere but needs a domain
with Android App Links verification, which the project does not have yet.

**Line notification and shortcuts.** While a member is in a line, a silent,
pinned notification shows their place with a live countdown (Settings →
"Line in notifications"). Long-pressing the app icon offers "Scan a machine"
and "Your lines".
