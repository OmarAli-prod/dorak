import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/repositories/firestore_queue_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

final class MemoryTransactionStore implements MachineTransactionStore {
  MemoryTransactionStore(this.machine);

  Machine machine;
  int writes = 0;
  Object? failure;

  @override
  Future<void> update(String machineId, MachineTransition change) async {
    if (failure != null) throw failure!;
    if (machineId != machine.id) {
      throw const QueueRepositoryException(
        QueueRepositoryFailure.machineNotFound,
      );
    }
    final next = change(machine);
    machine = next;
    writes++;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 4);
  late MemoryTransactionStore store;
  late FirestoreQueueRepository repository;

  Machine machine(String id, {int duration = 300}) => Machine(
    id: id,
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: duration,
    occupant: null,
    waiting: const [],
    updatedAt: now,
  );

  setUp(() {
    store = MemoryTransactionStore(machine('DRK-01'));
    repository = FirestoreQueueRepository.withStore(store);
  });

  test('applies a valid transition to the addressed machine', () async {
    await repository.updateMachine(
      'DRK-01',
      (current) => machine(current.id, duration: 301),
    );
    expect(store.machine.turnDurationSeconds, 301);
    expect(store.writes, 1);
  });

  test(
    'rejects invalid IDs and cross-document transitions before write',
    () async {
      for (final id in ['', ' ', 'machines/DRK-01']) {
        await expectLater(
          repository.updateMachine(id, (current) => current),
          throwsA(
            isA<QueueRepositoryException>().having(
              (error) => error.failure,
              'failure',
              QueueRepositoryFailure.invalidInput,
            ),
          ),
        );
      }
      await expectLater(
        repository.updateMachine('DRK-01', (_) => machine('DRK-02')),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.invalidInput,
          ),
        ),
      );
      expect(store.writes, 0);
    },
  );

  test(
    'missing machine and transition failures leave state unchanged',
    () async {
      await expectLater(
        repository.updateMachine('MISSING', (current) => current),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.machineNotFound,
          ),
        ),
      );
      await expectLater(
        repository.updateMachine('DRK-01', (_) => throw StateError('stale')),
        throwsStateError,
      );
      expect(store.machine.turnDurationSeconds, 300);
      expect(store.writes, 0);
    },
  );

  test('maps Firestore failures to unavailable', () async {
    store.failure = FirebaseException(
      plugin: 'cloud_firestore',
      code: 'unavailable',
    );
    await expectLater(
      repository.updateMachine('DRK-01', (current) => current),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.unavailable,
        ),
      ),
    );
    expect(store.writes, 0);
  });
}
