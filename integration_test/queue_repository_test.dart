import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart';
import 'package:dorak/repositories/firestore_queue_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('transactional updates persist and concurrent changes survive', (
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
    final machineId = 'DATA02-${DateTime.now().microsecondsSinceEpoch}';
    final document = firestore.collection('machines').doc(machineId);
    final fixture = Machine(
      id: machineId,
      name: 'Transaction test machine',
      muscleGroup: 'Test',
      turnDurationSeconds: 300,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.now().toUtc(),
    );
    try {
      await document.set(fixture.toMap());
      final first = FirestoreQueueRepository(firestore);
      final second = FirestoreQueueRepository(firestore);
      final reads = FirestoreMachineRepository(firestore);

      Machine increment(Machine current) => Machine(
        id: current.id,
        name: current.name,
        muscleGroup: current.muscleGroup,
        turnDurationSeconds: current.turnDurationSeconds + 1,
        occupant: current.occupant,
        waiting: current.waiting,
        updatedAt: current.updatedAt,
      );

      await Future.wait([
        first.updateMachine(machineId, increment),
        second.updateMachine(machineId, increment),
      ]);
      final persisted = await reads.getMachine(machineId);
      expect(persisted?.turnDurationSeconds, 302);
      final raw = await document.get(const GetOptions(source: Source.server));
      expect(raw.data()?['turnDurationSeconds'], 302);
      expect(raw.data()?['updatedAt'], isA<Timestamp>());
      await expectLater(
        first.updateMachine('DATA02-NONEXISTENT', increment),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.machineNotFound,
          ),
        ),
      );
    } finally {
      await auth.signOut();
    }
  });
}
