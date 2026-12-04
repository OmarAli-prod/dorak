import 'package:cloud_firestore/cloud_firestore.dart';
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

  testWidgets('Join persists occupant, waiters and concurrent joins', (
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
    final machineId = 'QUEUE01-${DateTime.now().microsecondsSinceEpoch}';
    final fixture = Machine(
      id: machineId,
      name: 'Join test machine',
      muscleGroup: 'Test',
      turnDurationSeconds: 300,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.now().toUtc(),
    );
    final document = firestore.collection('machines').doc(machineId);
    try {
      await document.set(fixture.toMap());
      final reads = FirestoreMachineRepository(firestore);
      JoinQueue client() => JoinQueue(FirestoreQueueRepository(firestore));
      const a = MemberIdentity(memberId: 'queue01-a', displayName: 'Alice');
      const b = MemberIdentity(memberId: 'queue01-b', displayName: 'Bob');
      const c = MemberIdentity(memberId: 'queue01-c', displayName: 'Carol');
      await client().join(machineId, a);
      final occupied = await reads.getMachine(machineId);
      expect(occupied?.occupant?.memberId, a.memberId);
      expect(occupied?.waiting, isEmpty);
      await Future.wait([
        client().join(machineId, b),
        client().join(machineId, c),
      ]);
      final queued = await reads.getMachine(machineId);
      expect(queued?.occupant?.memberId, a.memberId);
      expect(queued?.waiting.map((entry) => entry.memberId).toSet(), {
        b.memberId,
        c.memberId,
      });
      expect(queued?.waiting.length, 2);
      await expectLater(
        client().join(machineId, b),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.alreadyJoined,
          ),
        ),
      );
      await expectLater(
        client().join(machineId, a),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.alreadyJoined,
          ),
        ),
      );
      final unchanged = await reads.getMachine(machineId);
      const d = MemberIdentity(memberId: 'queue01-d', displayName: 'Dana');
      Future<QueueRepositoryFailure?> attemptDuplicate() async {
        try {
          await client().join(machineId, d);
          return null;
        } on QueueRepositoryException catch (error) {
          return error.failure;
        }
      }

      final outcomes = await Future.wait([
        attemptDuplicate(),
        attemptDuplicate(),
      ]);
      expect(outcomes.where((result) => result == null), hasLength(1));
      expect(
        outcomes.where(
          (result) => result == QueueRepositoryFailure.alreadyJoined,
        ),
        hasLength(1),
      );
      final afterConcurrentDuplicate = await reads.getMachine(machineId);
      expect(
        afterConcurrentDuplicate?.waiting.where(
          (entry) => entry.memberId == d.memberId,
        ),
        hasLength(1),
      );
      expect(
        unchanged?.waiting.map((entry) => entry.entryId),
        queued?.waiting.map((entry) => entry.entryId),
      );
      final raw = await document.get(const GetOptions(source: Source.server));
      expect(raw.data()?['updatedAt'], isA<Timestamp>());
    } finally {
      await auth.signOut();
    }
  });
}
