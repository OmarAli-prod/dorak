import 'package:dorak/domain/join_queue.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/member_identity.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

final class MemoryQueueRepository implements QueueRepository {
  MemoryQueueRepository(this.machine);

  Machine machine;
  int writes = 0;
  int evaluations = 1;

  @override
  Future<void> updateMachine(String machineId, MachineTransition change) async {
    if (machineId != machine.id) {
      throw const QueueRepositoryException(
        QueueRepositoryFailure.machineNotFound,
      );
    }
    for (var i = 0; i < evaluations; i++) {
      final next = change(machine);
      if (i == evaluations - 1) {
        machine = next;
        writes++;
      }
    }
  }
}

void main() {
  final at = DateTime.utc(2026, 12, 4, 12);
  const a = MemberIdentity(memberId: 'a', displayName: 'Alice');
  const b = MemberIdentity(memberId: 'b', displayName: ' Bob ');
  const c = MemberIdentity(memberId: 'c', displayName: 'Carol');

  Machine free() => Machine(
    id: 'DRK-01',
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: 300,
    occupant: null,
    waiting: const [],
    updatedAt: at,
  );

  late MemoryQueueRepository store;
  late int idCount;
  late JoinQueue join;

  setUp(() {
    store = MemoryQueueRepository(free());
    idCount = 0;
    join = JoinQueue(
      store,
      createId: () => 'command-${++idCount}',
      clock: () => at,
    );
  });

  test(
    'first join assigns occupant; busy joins append in FIFO order',
    () async {
      await join.join('DRK-01', a);
      expect(store.machine.status, MachineStatus.busy);
      expect(store.machine.occupant?.memberId, 'a');
      expect(store.machine.occupant?.turnId, 'command-2');
      expect(store.machine.occupant?.startedAt, at);
      expect(store.machine.waiting, isEmpty);

      await join.join('DRK-01', b);
      await join.join('DRK-01', c);
      expect(store.machine.status, MachineStatus.queued);
      expect(store.machine.occupant?.memberId, 'a');
      expect(store.machine.waiting.map((entry) => entry.memberId), ['b', 'c']);
      expect(store.machine.waiting.map((entry) => entry.entryId), [
        'command-3',
        'command-5',
      ]);
      expect(store.machine.waiting.first.displayName, 'Bob');
      expect(store.machine.waiting.first.joinedAt, at);
      expect(store.writes, 3);
    },
  );

  test('occupant and waiter cannot join twice; state is unchanged', () async {
    await join.join('DRK-01', a);
    await join.join('DRK-01', b);
    final before = store.machine.toMap();
    for (final member in [a, b]) {
      await expectLater(
        join.join('DRK-01', member),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.alreadyJoined,
          ),
        ),
      );
    }
    expect(store.machine.toMap(), before);
    expect(store.writes, 2);
  });

  test('invalid identity, name and command IDs cannot mutate queue', () async {
    for (final member in [
      const MemberIdentity(memberId: '', displayName: 'Alice'),
      const MemberIdentity(memberId: 'a'),
      const MemberIdentity(memberId: 'a', displayName: ' '),
      MemberIdentity(memberId: 'a', displayName: 'x' * 41),
    ]) {
      await expectLater(
        join.join('DRK-01', member),
        throwsA(isA<QueueRepositoryException>()),
      );
    }
    final badIds = JoinQueue(store, createId: () => 'same', clock: () => at);
    await expectLater(
      badIds.join('DRK-01', a),
      throwsA(isA<QueueRepositoryException>()),
    );
    expect(store.writes, 0);
  });

  test('transaction retries reuse IDs and timestamp', () async {
    store.evaluations = 3;
    await join.join('DRK-01', a);
    expect(idCount, 2);
    expect(store.machine.occupant?.turnId, 'command-2');
    expect(store.machine.occupant?.startedAt, at);
    expect(store.writes, 1);
  });

  test('missing machine propagates without a write', () async {
    await expectLater(
      join.join('MISSING', a),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.machineNotFound,
        ),
      ),
    );
    expect(store.writes, 0);
  });
}
