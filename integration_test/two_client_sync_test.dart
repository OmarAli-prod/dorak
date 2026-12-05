import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/domain/done_queue.dart';
import 'package:dorak/domain/join_queue.dart';
import 'package:dorak/domain/leave_queue.dart';
import 'package:dorak/domain/wait_estimator.dart';
import 'package:dorak/firebase_options.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/member_identity.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart';
import 'package:dorak/repositories/firestore_queue_repository.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Future<Machine> _nextMatching(
  StreamIterator<Machine?> events,
  bool Function(Machine) matches,
) async {
  while (await events.moveNext().timeout(const Duration(seconds: 20))) {
    final machine = events.current;
    if (machine != null && matches(machine)) return machine;
  }
  throw StateError('Machine stream ended before the expected state');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two independent clients receive the full queue sequence', (
    tester,
  ) async {
    const email = String.fromEnvironment('CORE01_TEST_EMAIL');
    const password = String.fromEnvironment('CORE01_TEST_PASSWORD');
    if (email.isEmpty || password.isEmpty) {
      throw StateError(
        'CORE01_TEST_EMAIL and CORE01_TEST_PASSWORD are required',
      );
    }

    await FirebaseBootstrap.initialize();
    final appB = await Firebase.initializeApp(
      name: 'qa01-client-b',
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final authA = FirebaseAuth.instance;
    final authB = FirebaseAuth.instanceFor(app: appB);
    final firestoreA = FirebaseFirestore.instance;
    final firestoreB = FirebaseFirestore.instanceFor(app: appB);
    StreamIterator<Machine?>? watcherA;
    StreamIterator<Machine?>? watcherB;

    try {
      await authA.signInWithEmailAndPassword(email: email, password: password);
      await authB.signInWithEmailAndPassword(email: email, password: password);
      final suffix = DateTime.now().microsecondsSinceEpoch;
      final machineId = 'QA01-$suffix-A';
      final otherId = 'QA01-$suffix-B';
      Machine free(String id) => Machine(
        id: id,
        name: 'QA two-client fixture',
        muscleGroup: 'Test',
        turnDurationSeconds: 300,
        occupant: null,
        waiting: const [],
        updatedAt: DateTime.now().toUtc(),
      );
      await firestoreA
          .collection('machines')
          .doc(machineId)
          .set(free(machineId).toMap());
      await firestoreA
          .collection('machines')
          .doc(otherId)
          .set(free(otherId).toMap());

      final readsA = FirestoreMachineRepository(firestoreA);
      final readsB = FirestoreMachineRepository(firestoreB);
      final queueA = FirestoreQueueRepository(firestoreA);
      final queueB = FirestoreQueueRepository(firestoreB);
      watcherA = StreamIterator(readsA.watchMachine(machineId));
      watcherB = StreamIterator(readsB.watchMachine(machineId));
      await _nextMatching(watcherA, (machine) => machine.occupant == null);
      await _nextMatching(watcherB, (machine) => machine.occupant == null);
      expect((await readsA.getMachine(otherId))?.occupant, isNull);
      expect((await readsB.getMachine(otherId))?.occupant, isNull);

      const a = MemberIdentity(memberId: 'qa01-a', displayName: 'Alice');
      const b = MemberIdentity(memberId: 'qa01-b', displayName: 'Bob');
      await JoinQueue(queueA).join(machineId, a);
      for (final watcher in [watcherA, watcherB]) {
        await _nextMatching(
          watcher,
          (machine) => machine.occupant?.memberId == a.memberId,
        );
      }

      await JoinQueue(queueB).join(machineId, b);
      for (final watcher in [watcherA, watcherB]) {
        final queued = await _nextMatching(
          watcher,
          (machine) => machine.waiting
              .map((entry) => entry.memberId)
              .contains(b.memberId),
        );
        expect(queued.occupant?.memberId, a.memberId);
        expect(estimateWaitSeconds(queued, memberId: b.memberId), 300);
      }

      final beforeLeave = (await readsB.getMachine(machineId))!;
      await LeaveQueue(queueB)
          .leave(machineId, b.memberId, beforeLeave.waiting.single.entryId);
      for (final watcher in [watcherA, watcherB]) {
        await _nextMatching(
          watcher,
          (machine) =>
              machine.occupant?.memberId == a.memberId &&
              machine.waiting.isEmpty,
        );
      }

      await JoinQueue(queueB).join(machineId, b);
      for (final watcher in [watcherA, watcherB]) {
        await _nextMatching(
          watcher,
          (machine) => machine.waiting.singleOrNull?.memberId == b.memberId,
        );
      }
      final beforeDone = (await readsA.getMachine(machineId))!;
      await DoneQueue(queueA)
          .done(machineId, a.memberId, beforeDone.occupant!.turnId);
      for (final watcher in [watcherA, watcherB]) {
        final promoted = await _nextMatching(
          watcher,
          (machine) =>
              machine.occupant?.memberId == b.memberId &&
              machine.waiting.isEmpty,
        );
        expect(promoted.occupant?.memberId, b.memberId);
      }

      final beforeFree = (await readsB.getMachine(machineId))!;
      await DoneQueue(queueB)
          .done(machineId, b.memberId, beforeFree.occupant!.turnId);
      for (final watcher in [watcherA, watcherB]) {
        await _nextMatching(
          watcher,
          (machine) => machine.occupant == null && machine.waiting.isEmpty,
        );
      }
      expect((await readsA.getMachine(otherId))?.occupant, isNull);
      expect((await readsB.getMachine(otherId))?.waiting, isEmpty);
    } finally {
      await watcherA?.cancel();
      await watcherB?.cancel();
      await authB.signOut();
      await authA.signOut();
      await appB.delete();
    }
  });
}
