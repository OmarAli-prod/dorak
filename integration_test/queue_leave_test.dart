import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/domain/join_queue.dart';
import 'package:dorak/domain/leave_queue.dart';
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

  testWidgets('Leave preserves order and rejects stale and concurrent replay', (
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
    final machineId = 'QUEUE02-${DateTime.now().microsecondsSinceEpoch}';
    final document = firestore.collection('machines').doc(machineId);
    final fixture = Machine(
      id: machineId,
      name: 'Leave test machine',
      muscleGroup: 'Test',
      turnDurationSeconds: 300,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      await document.set(fixture.toMap());
      final reads = FirestoreMachineRepository(firestore);
      final repository = FirestoreQueueRepository(firestore);
      final join = JoinQueue(repository);
      final leave = LeaveQueue(repository);
      const a = MemberIdentity(memberId: 'queue02-a', displayName: 'Alice');
      const b = MemberIdentity(memberId: 'queue02-b', displayName: 'Bob');
      const c = MemberIdentity(memberId: 'queue02-c', displayName: 'Carol');
      const d = MemberIdentity(memberId: 'queue02-d', displayName: 'Dana');
      for (final member in [a, b, c, d]) {
        await join.join(machineId, member);
      }
      final initial = (await reads.getMachine(machineId))!;
      final oldB = initial.waiting.first.entryId;
      final cEntry = initial.waiting[1].entryId;
      await leave.leave(machineId, b.memberId, oldB);
      final afterLeave = (await reads.getMachine(machineId))!;
      expect(afterLeave.occupant?.memberId, a.memberId);
      expect(afterLeave.waiting.map((entry) => entry.memberId), [
        c.memberId,
        d.memberId,
      ]);

      await join.join(machineId, b);
      final beforeReplay = (await reads.getMachine(machineId))!;
      await expectLater(
        leave.leave(machineId, b.memberId, oldB),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.staleEntry,
          ),
        ),
      );
      expect(
        (await reads.getMachine(machineId))!.waiting
            .map((entry) => entry.entryId),
        beforeReplay.waiting.map((entry) => entry.entryId),
      );

      Future<QueueRepositoryFailure?> attempt() async {
        try {
          await LeaveQueue(FirestoreQueueRepository(firestore))
              .leave(machineId, c.memberId, cEntry);
          return null;
        } on QueueRepositoryException catch (error) {
          return error.failure;
        }
      }

      final outcomes = await Future.wait([attempt(), attempt()]);
      expect(outcomes.where((result) => result == null), hasLength(1));
      expect(
        outcomes.where((result) => result == QueueRepositoryFailure.notWaiting),
        hasLength(1),
      );
      final finalState = (await reads.getMachine(machineId))!;
      expect(finalState.waiting.map((entry) => entry.memberId), [
        d.memberId,
        b.memberId,
      ]);
      final raw = await document.get(const GetOptions(source: Source.server));
      expect(raw.data()?['updatedAt'], isA<Timestamp>());
    } finally {
      await auth.signOut();
    }
  });
}
