import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/domain/done_queue.dart';
import 'package:dorak/domain/join_queue.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/member_identity.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart';
import 'package:dorak/repositories/firestore_queue_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Done promotes FIFO once, rejects replay, and eventually frees', (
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
    final auth = FirebaseAuth.instance;
    await auth.signInWithEmailAndPassword(email: email, password: password);
    final firestore = FirebaseFirestore.instance;
    final machineId = 'QUEUE03-${DateTime.now().microsecondsSinceEpoch}';
    final document = firestore.collection('machines').doc(machineId);
    final fixture = Machine(
      id: machineId,
      name: 'Done test machine',
      muscleGroup: 'Test',
      turnDurationSeconds: 300,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      await document.set(fixture.toMap());
      final reads = FirestoreMachineRepository(firestore);
      JoinQueue join() => JoinQueue(FirestoreQueueRepository(firestore));
      DoneQueue done() => DoneQueue(FirestoreQueueRepository(firestore));
      const a = MemberIdentity(memberId: 'queue03-a', displayName: 'Alice');
      const b = MemberIdentity(memberId: 'queue03-b', displayName: 'Bob');
      const c = MemberIdentity(memberId: 'queue03-c', displayName: 'Carol');
      for (final member in [a, b, c]) {
        await join().join(machineId, member);
      }
      final firstTurn = (await reads.getMachine(machineId))!.occupant!.turnId;
      Future<QueueRepositoryFailure?> attemptFirstDone() async {
        try {
          await done().done(machineId, a.memberId, firstTurn);
          return null;
        } on QueueRepositoryException catch (error) {
          return error.failure;
        }
      }

      final outcomes = await Future.wait([
        attemptFirstDone(),
        attemptFirstDone(),
      ]);
      expect(outcomes.where((result) => result == null), hasLength(1));
      expect(
        outcomes.where(
          (result) => result == QueueRepositoryFailure.notOccupant,
        ),
        hasLength(1),
      );
      final afterA = (await reads.getMachine(machineId))!;
      expect(afterA.occupant?.memberId, b.memberId);
      expect(afterA.waiting.map((entry) => entry.memberId), [c.memberId]);
      expect(afterA.occupant?.turnId, isNot(firstTurn));

      await join().join(machineId, a);
      await done().done(machineId, b.memberId, afterA.occupant!.turnId);
      final afterB = (await reads.getMachine(machineId))!;
      expect(afterB.occupant?.memberId, c.memberId);
      expect(afterB.waiting.map((entry) => entry.memberId), [a.memberId]);
      await done().done(machineId, c.memberId, afterB.occupant!.turnId);
      final afterC = (await reads.getMachine(machineId))!;
      expect(afterC.occupant?.memberId, a.memberId);
      expect(afterC.waiting, isEmpty);
      await expectLater(
        done().done(machineId, a.memberId, firstTurn),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.staleTurn,
          ),
        ),
      );
      expect(
        (await reads.getMachine(machineId))!.occupant?.turnId,
        afterC.occupant?.turnId,
      );
      await done().done(machineId, a.memberId, afterC.occupant!.turnId);
      final free = (await reads.getMachine(machineId))!;
      expect(free.status, MachineStatus.free);
      await expectLater(
        done().done(machineId, a.memberId, afterC.occupant!.turnId),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.notOccupant,
          ),
        ),
      );
      final raw = await document.get(const GetOptions(source: Source.server));
      expect(raw.data()?['occupant'], isNull);
      expect(raw.data()?['waiting'], isEmpty);
      expect(raw.data()?['updatedAt'], isA<Timestamp>());
    } finally {
      await auth.signOut();
    }
  });
}
