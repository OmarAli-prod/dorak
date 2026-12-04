# Dorak (دورك) — Technical Design Document

**Milestone:** Phase 2 — Core Functionality and Data Handling (Week 8)  
**Version:** 1.0 | **Status:** Proposed implementation specification  
**Stack:** Flutter, Dart, Provider, Firebase Cloud Firestore  
**Target:** Android

## 1. Purpose and scope

Replace Phase 1 mock data with persistent, synchronized machine and queue state. Deliver working Join, Leave and Done operations, camera QR scanning, validated forms and user feedback. Completion is determined by acceptance tests, not code generation or screenshots alone.

### Requirements traceability

| ID | Course Phase 2 requirement | Implementation | Evidence |
|---|---|---|---|
| R1 | Persistent data storage | Firestore machines and queues | Restart and retrieve persisted state |
| R2 | State management | Provider | UI updates automatically from state changes |
| R3 | API/network call | Firestore remote reads and writes | Two online clients synchronize; confirm with instructor that Firestore satisfies this requirement |
| R4 | Forms, validation and feedback | Temporary member profile form; operation feedback | Invalid input rejected; valid input persists; failures displayed |
| R5 | Device feature | Camera QR scanner | Scan physical machine QR on Android |

Dorak-specific requirements: machine dashboard, FIFO queue, Join/Leave/Done, wait estimates, QR navigation and synchronization. Phase 3 features are excluded: full authentication and roles, planner, kiosk, notifications, claim timer, admin tools, QR generation and release packaging.

## 2. Architecture

Use a lightweight layered structure, retaining existing Phase 1 screens where possible.

```mermaid
flowchart TD
  UI[Screens and widgets] --> P[Providers]
  P --> R[Repository interfaces]
  R --> F[Firestore implementations]
  F --> DB[(Firestore)]
  F --> D[Pure queue transition logic]
  UI --> S[QR scanner adapter]
  S --> P
  P --> I[Temporary identity storage]
```

- Presentation: rendering, input and navigation; no direct Firestore calls.
- Providers: subscribe to repositories, expose state, coordinate commands and feedback.
- Domain: immutable models, pure queue transition functions and wait calculation.
- Repositories: persistence, serialization, atomic mutations and streams.
- Infrastructure: Firebase configuration, camera and local identity storage.

Suggested structure (adapt to existing repository rather than rewriting it):

```text
lib/
  main.dart
  models/
    machine.dart
    queue_entry.dart
  domain/
    queue_rules.dart
    wait_estimator.dart
  repositories/
    machine_repository.dart
    queue_repository.dart
    firestore_machine_repository.dart
    firestore_queue_repository.dart
  providers/
    machine_provider.dart
    queue_provider.dart
    member_provider.dart
  services/
    member_identity_service.dart
    qr_service.dart
  screens/
  widgets/
test/
  unit/
  widget/
integration_test/
```

## 3. Data design

For this small prototype, store each machine and its ordered queue in one document. This permits atomic read-modify-write operations without coordinating multiple documents. Revisit this design if queues become large or write contention becomes significant.

Path: `machines/{machineId}`

| Field | Type | Constraint |
|---|---|---|
| name | String | Nonempty |
| muscleGroup | String | Nonempty |
| turnDurationSeconds | Integer | Positive |
| occupant | Map or null | At most one active member |
| waiting | Array of maps | Ordered FIFO; no duplicate member IDs |
| updatedAt | Timestamp | Server timestamp on mutations |

Occupant: `memberId`, `displayName`, `turnId`, `startedAt`.
Waiting entry: `memberId`, `displayName`, `entryId`, `joinedAt`.
Use stable unique entry and turn IDs. Generate command IDs outside retried transactions. Use timestamps for display, not queue ordering. FIFO order is the committed append order, not necessarily the arrival order of simultaneous network requests. Store timestamp values using Firestore-compatible values; do not use server timestamp sentinels inside array elements. A client timestamp can be used for entry display in this prototype, with its limitations documented.

Derived status:
- FREE: occupant is null and waiting is empty.
- BUSY: occupant exists and waiting is empty.
- QUEUED: occupant exists and waiting is nonempty.

Do not persist a redundant status field. An empty occupant with waiting entries is invalid.

### 3.1 Temporary identity

Persist a generated member ID and validated display name locally. Different installations must have different IDs. This is a development-only identity, not authentication. Use an emulator or access-controlled development environment; never deploy publicly writable Firestore rules. Full member/admin authentication is deferred to Phase 3. Application-level ownership checks do not provide security against malicious clients.

## 4. Repository contracts

The following signatures are illustrative Dart interfaces; exact naming may follow existing code conventions.

```dart
abstract interface class MachineRepository {
  Stream<List<Machine>> watchMachines();
  Stream<Machine?> watchMachine(String machineId);
}

abstract interface class QueueRepository {
  Future<void> join(String machineId, Member member, String entryId);
  Future<void> leave(String machineId, String memberId, String entryId);
  Future<void> done(String machineId, String memberId, String turnId);
}
```

Mutations return success or typed domain failures. Suggested failures: machineNotFound, alreadyJoined, notWaiting, notOccupant, staleTurn, invalidInput, unavailable. Providers translate failures into human-readable feedback. All mutations use Firestore transactions; no blind overwrite of previously read queue data. Transaction callbacks must not navigate, notify listeners or produce external side effects because retries are possible.

## 5. Queue behavior

| Command | Preconditions | Atomic result |
|---|---|---|
| Join free | Valid member; no existing membership on machine | Set occupant with new turn ID |
| Join busy | Member is neither occupant nor waiter | Append waiting entry |
| Leave | Matching waiting entry belongs to member | Remove that entry; preserve other entries' order |
| Done with waiters | Member and turn ID match occupant | Remove first waiter and promote to occupant with a new turn ID |
| Done without waiters | Member and turn ID match occupant | Clear occupant |

Reject invalid or stale operations without modifying state. Duplicate Join must not create another entry. Leave applies only to waiting members; occupants use Done. The same member may queue for multiple different machines during Phase 2; cross-machine scheduling is deferred. Immediate promotion is a Phase 2 simplification; Phase 3 introduces the claim window.

```mermaid
stateDiagram-v2
  [*] --> Free
  Free --> Busy: Join
  Busy --> Queued: Another member joins
  Busy --> Free: Done
  Queued --> Queued: Join / Leave / Done with waiters remaining
  Queued --> Busy: Last waiter leaves or is promoted
```

### 5.1 Invariants

1. At most one occupant per machine.
2. No duplicate member ID among occupant and waiters on the same machine.
3. Queue order follows committed append order.
4. Leave preserves relative order of remaining waiters.
5. Done promotes at most one waiter.
6. Stale commands cannot complete a later turn or remove a later queue entry.
7. Concurrent operations preserve all invariants.

### 5.2 Estimated wait

For Phase 2 use a deterministic approximation. Let D be configured turn duration and k be the number of waiting members ahead of the requesting member. For an occupied machine, estimated wait = (1 + k) × D. For a prospective new member, k is the current waiting count. Free machine or current occupant: zero. This intentionally ignores elapsed turn time; label the result as an estimate. Recalculate whenever the queue changes. No timer or predictive scheduler is required.

## 6. Provider and UI contracts

Providers expose loading, ready, empty and error states for reads, plus pending and failure state for commands. Use the Firestore stream as authoritative shared state; do not independently mutate copies of queues in widgets. Disable repeated command taps while pending; backend transactions still protect against simultaneous clients. Cancel subscriptions on disposal or machine changes.

Dashboard: live machine list, derived status, queue count, wait estimate and muscle-group filter. Machine detail: occupant, waiting list, own position and appropriate action buttons. A waiting member sees Leave; occupant sees Done; nonparticipant sees Join. Missing machines and backend failures display feedback and a retry/back path. Preserve existing navigation, theme and responsive layout.

### 6.1 QR contract

Use a text payload of the form `dorak:machine:<machineId>` (proposed format). Validate prefix and nonempty ID, resolve the machine through its repository, and open the matching detail screen once. Unknown machines, malformed codes, denied camera permission and scanner errors must not crash the app. Pause or guard repeated scan callbacks during navigation. Generate test QR codes externally; admin QR generation is Phase 3.

### 6.2 Form contract

Use the existing profile screen or a simple temporary member setup form. Trim display name; require 1–40 characters after trimming. Reject invalid input with inline feedback; save valid values locally; show persistence failure and allow retry. This form is proposed to satisfy R4 without pulling admin features into Phase 2.

## 7. Implementation backlog

Each ticket is a separate reviewable unit. Do not close a ticket until its acceptance criteria and applicable tests pass. Dependencies indicate integration order; developers can work against mocks before dependencies are merged.

| Ticket | Work | Depends on | Acceptance criteria |
|---|---|---|---|
| CORE-01 | Firebase setup | None | App initializes; remote test read/write succeeds; teammate setup documented |
| CORE-02 | Models and serialization | None | Machine and entry models serialize/deserialize correctly; invalid fixtures tested |
| CORE-03 | Temporary identity | None | ID survives restart; separate installations have distinct IDs |
| DATA-01 | Machine repository | CORE-01/02 | Seed at least five machines; read/listen; empty/error states supported |
| DATA-02 | Transactional queue repository | CORE-01/02 | Atomic mutations against shared documents; persistence verified |
| QUEUE-01 | Join | DATA-02, CORE-03 | Free machine assigns occupant; busy appends; duplicates rejected; concurrent joins preserved |
| QUEUE-02 | Leave | QUEUE-01 | Remove own matching entry; order preserved; stale/invalid leave rejected |
| QUEUE-03 | Done | QUEUE-01 | Matching occupant advances FIFO; empty queue frees machine; repeated/stale Done rejected |
| QUEUE-04 | Wait estimation | CORE-02 | Free/occupied/queued estimates correct; deterministic tests pass |
| STATE-01 | Providers | DATA-01/02 | Streams update listeners; read/command states exposed; subscriptions disposed |
| UI-01 | Live dashboard | STATE-01, QUEUE-04 | No mock machine data; accurate status/count/wait; filter works |
| UI-02 | Machine details | STATE-01, QUEUE-01/02/03 | Correct buttons and live state; repeated taps guarded; failures visible |
| QR-01 | QR scanner | DATA-01 | Valid physical QR navigates once; invalid/missing/permission denied handled |
| UI-03 | Profile form | CORE-03 | Invalid names rejected; valid name persists; success/failure feedback |
| QA-01 | Integration and evidence | All | Quality gates pass; two-client demo and physical camera test recorded |

### 7.1 Suggested assignment (three developers)

- A: CORE-01, CORE-02, DATA-01, DATA-02, QUEUE-01, QUEUE-03.
- B: STATE-01, UI-01, UI-02, QUEUE-04, QUEUE-02 (coordinate repository changes with A).
- C: CORE-03, QR-01, UI-03, QA-01; independently author queue test scenarios and help test A/B implementations.

First agree on models, contracts and queue behavior. Then work in parallel. All developers own tests for their tickets; C coordinates final verification rather than being solely responsible for quality.

## 8. Test specification

Use pure Dart unit tests for domain rules, Flutter widget tests for UI states and validation, and Firestore emulator integration tests for transaction behavior. Test real network synchronization separately on the controlled development backend. A real Android device is required for camera verification. Tests must assert resulting state, not just that a method returned successfully.

| ID | Scenario | Expected outcome | Level |
|---|---|---|---|
| T01 | A joins free machine | Occupant A; queue empty | Unit/integration |
| T02 | B joins occupied machine | Occupant A; queue [B] | Unit/integration |
| T03 | C joins after B | Queue [B,C] | Unit |
| T04 | B joins again; A joins again | No duplicates; state unchanged | Unit/integration |
| T05 | B leaves [B,C] | Queue [C] | Unit |
| T06 | A completes with [B,C] | Occupant B; queue [C] | Unit/integration |
| T07 | Last occupant completes | Free; empty queue | Unit |
| T08 | Nonoccupant attempts Done | Rejected; unchanged | Unit |
| T09 | B/C simultaneously join | Both exactly once; FIFO by commit order | Integration |
| T10 | A submits same Done concurrently | Exactly one promotion | Integration |
| T11 | Old Done replayed after A later rejoins | Later turn unaffected | Integration |
| T12 | Old Leave replayed after member rejoins | New entry unaffected | Unit/integration |
| T13 | App restart | Shared queue and local ID preserved | Integration/manual |
| T14 | Second client joins | First client updates without refresh | Integration/manual |
| T15 | Valid QR scanned | Correct machine opens once | Device |
| T16 | Invalid or unknown QR scanned | Feedback; no incorrect navigation | Widget/device |
| T17 | Camera permission denied | Feedback; no crash | Device |
| T18 | Blank/overlong name submitted | Rejected with feedback | Unit/widget |
| T19 | Valid name submitted and app restarted | Name persists | Widget/manual |
| T20 | Backend request fails | Error visible; retry/recovery possible | Widget/integration |
| T21 | Machine collection empty | Empty state displayed | Widget |
| T22 | Wait calculation at D=300, two ahead | 900 seconds for waiting member | Unit |
| T23 | Filter by muscle group | Correct subset; database unchanged | Widget |
| T24 | Navigate away from subscribed screen | Subscription disposed; no stale updates | Unit/widget |
| T25 | Roundtrip machine serialization | All relevant values preserved | Unit |
| T26 | Machine A mutated | Machine B unchanged | Integration |

Start each scenario with an explicit fixture or reset the development dataset. Never make tests depend on execution order. For concurrency cases, use independent clients where possible and assert final persisted state. Record pass/fail and evidence for each case; no test results are claimed by this document.

## 9. Definition of Done

Every ticket requires:

- [ ] Ticket-specific acceptance criteria satisfied.
- [ ] Relevant automated tests added and passing, or manual evidence recorded where automation is impractical.
- [ ] No new analyzer issues or unrelated changes.
- [ ] No duplicated queue rules or bypass of repository interfaces.
- [ ] Failure paths tested, not only happy paths.
- [ ] Another team member reviewed the code and evidence.
- [ ] Pull request merged into the shared branch.

Quality gates from repository root:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Run `flutter test integration_test` against the configured emulator/device with the documented Firebase emulator setup. Add these checks to CI where practical. Document environment prerequisites and seed/reset steps in README. Do not claim passing integration tests based solely on unit test results.

## 10. Phase acceptance demonstration

1. Launch two clients using separate member identities against the same controlled Firestore backend.
2. Verify both show the same seeded machines.
3. A scans a physical machine QR and joins a free machine.
4. Both clients show A as occupant.
5. B joins; both show B waiting and the expected estimated wait.
6. B leaves; verify both update, then B joins again.
7. A presses Done; B is promoted on both clients.
8. Restart one client; verify persisted state and identity.
9. B presses Done; both show free.
10. Demonstrate invalid QR, invalid form and failed request feedback.
11. Show automated test results and trace each of the five course requirements to evidence.

**Phase exit criteria:** all mandatory tickets accepted, T01–T26 verified, all five course requirements demonstrated, no unresolved critical defects or queue invariant violations. Record any noncritical known defects and their disposition.

## 11. AI-assisted implementation protocol

Give the coding agent one ticket and its acceptance criteria, not the entire phase. Require inspection of existing code, adherence to interfaces, minimal changes and relevant tests. Require a report of files changed, commands actually run, results and unverified behavior. Never weaken tests to obtain a pass. Have another developer verify the outcome independently. The course requires original, documented code; confirm the instructor's AI policy before submission.

## 12. Decisions, limitations and sources

This is a proposed design based on the two supplied documents, not an audit of the existing Flutter repository. Single-document queue storage, temporary local identities, immediate promotion, wait formula, QR payload format, form validation limits, test count and three-person assignment are proposed engineering decisions, not explicit course mandates. Reconcile them with existing code before implementation. Confirm Firestore satisfies the separate API/network criterion with the instructor; if not, add a narrowly scoped real API integration with its own acceptance tests. No implementation or test execution has been performed.

Sources:
- *Dorak (دورك), a gym queue application*, pp. 1–3: use cases, modules, Phase 2 and Phase 3 milestones.
- *End of Term Project Documentation — SWAPD 402 (Mobile Application Development)*, pp. 1–2: Phase 2 requirements and general project notes (uploaded filename: SWAPD404_Project_Documentation.pdf).
