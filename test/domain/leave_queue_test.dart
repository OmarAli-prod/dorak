import 'package:dorak/domain/leave_queue.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

final class MemoryQueueRepository implements QueueRepository {
  MemoryQueueRepository(this.machine);

  Machine machine;
  int writes = 0;

  @override
  Future<void> updateMachine(String machineId, MachineTransition change) async {
    if (machineId != machine.id) {
      throw const QueueRepositoryException(
        QueueRepositoryFailure.machineNotFound,
      );
    }
    machine = change(machine);
    writes++;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 5);
  QueueEntry entry(String member, String id) => QueueEntry(
    memberId: member,
    displayName: member.toUpperCase(),
    entryId: id,
    joinedAt: now,
  );
  Machine fixture([List<QueueEntry>? waiting]) => Machine(
    id: 'DRK-01',
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: 300,
    occupant: MachineOccupant(
      memberId: 'a',
      displayName: 'Alice',
      turnId: 'turn-a',
      startedAt: now,
    ),
    waiting:
        waiting ??
        [entry('b', 'entry-b'), entry('c', 'entry-c'), entry('d', 'entry-d')],
    updatedAt: now,
  );

  late MemoryQueueRepository store;
  late LeaveQueue leave;
  setUp(() {
    store = MemoryQueueRepository(fixture());
    leave = LeaveQueue(store);
  });

  test('removes only matching waiter and preserves relative order', () async {
    await leave.leave('DRK-01', 'c', 'entry-c');
    expect(store.machine.occupant?.memberId, 'a');
    expect(store.machine.waiting.map((entry) => entry.memberId), ['b', 'd']);
    expect(store.machine.waiting.map((entry) => entry.entryId), [
      'entry-b',
      'entry-d',
    ]);
    expect(store.writes, 1);
  });

  test('last waiter leaves occupied machine busy, not free', () async {
    store.machine = fixture([entry('b', 'entry-b')]);
    await leave.leave('DRK-01', 'b', 'entry-b');
    expect(store.machine.status, MachineStatus.busy);
    expect(store.machine.occupant?.memberId, 'a');
    expect(store.machine.waiting, isEmpty);
  });

  test(
    'occupant, nonwaiter and replayed Leave are rejected unchanged',
    () async {
      for (final (member, id) in [('a', 'turn-a'), ('absent', 'entry-x')]) {
        await expectLater(
          leave.leave('DRK-01', member, id),
          throwsA(
            isA<QueueRepositoryException>().having(
              (error) => error.failure,
              'failure',
              QueueRepositoryFailure.notWaiting,
            ),
          ),
        );
      }
      await leave.leave('DRK-01', 'b', 'entry-b');
      final beforeReplay = store.machine.toMap();
      await expectLater(
        leave.leave('DRK-01', 'b', 'entry-b'),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.notWaiting,
          ),
        ),
      );
      expect(store.machine.toMap(), beforeReplay);
      expect(store.writes, 1);
    },
  );

  test('old entry ID cannot remove a later entry by the same member', () async {
    store.machine = fixture([entry('b', 'entry-new')]);
    final before = store.machine.toMap();
    await expectLater(
      leave.leave('DRK-01', 'b', 'entry-old'),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.staleEntry,
        ),
      ),
    );
    expect(store.machine.toMap(), before);
    expect(store.writes, 0);
  });

  test('wrong owner and invalid inputs never write', () async {
    await expectLater(
      leave.leave('DRK-01', 'c', 'entry-b'),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.staleEntry,
        ),
      ),
    );
    for (final (member, id) in [(' ', 'entry-b'), ('b', ' ')]) {
      await expectLater(
        leave.leave('DRK-01', member, id),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.invalidInput,
          ),
        ),
      );
    }
    expect(store.writes, 0);
  });
}
