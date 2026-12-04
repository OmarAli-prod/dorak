import 'package:dorak/domain/done_queue.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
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
  final old = DateTime.utc(2026, 12, 4);
  final now = DateTime.utc(2026, 12, 5);
  QueueEntry entry(String member, String id) => QueueEntry(
    memberId: member,
    displayName: member.toUpperCase(),
    entryId: id,
    joinedAt: old,
  );
  Machine fixture({List<QueueEntry>? waiting, bool occupied = true}) => Machine(
    id: 'DRK-01',
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: 300,
    occupant: occupied
        ? MachineOccupant(
            memberId: 'a',
            displayName: 'Alice',
            turnId: 'turn-a',
            startedAt: old,
          )
        : null,
    waiting: waiting ?? const [],
    updatedAt: old,
  );

  late MemoryQueueRepository store;
  late DoneQueue done;
  late int idCount;
  setUp(() {
    store = MemoryQueueRepository(
      fixture(waiting: [entry('b', 'entry-b'), entry('c', 'entry-c')]),
    );
    idCount = 0;
    done = DoneQueue(
      store,
      createId: () => 'new-turn-${++idCount}',
      clock: () => now,
    );
  });

  test(
    'Done promotes exactly first waiter with new turn and preserves order',
    () async {
      await done.done('DRK-01', 'a', 'turn-a');
      expect(store.machine.occupant?.memberId, 'b');
      expect(store.machine.occupant?.displayName, 'B');
      expect(store.machine.occupant?.turnId, 'new-turn-1');
      expect(store.machine.occupant?.startedAt, now);
      expect(store.machine.waiting.map((entry) => entry.memberId), ['c']);
      expect(store.machine.waiting.single.entryId, 'entry-c');
      expect(store.writes, 1);
    },
  );

  test('Done with no waiters frees the machine', () async {
    store.machine = fixture();
    await done.done('DRK-01', 'a', 'turn-a');
    expect(store.machine.status, MachineStatus.free);
    expect(store.machine.occupant, isNull);
    expect(store.machine.waiting, isEmpty);
  });

  test(
    'nonoccupant, empty machine, stale turn and replay are rejected',
    () async {
      for (final (member, turn, failure) in [
        ('b', 'turn-a', QueueRepositoryFailure.notOccupant),
        ('a', 'old-turn', QueueRepositoryFailure.staleTurn),
      ]) {
        await expectLater(
          done.done('DRK-01', member, turn),
          throwsA(
            isA<QueueRepositoryException>().having(
              (error) => error.failure,
              'failure',
              failure,
            ),
          ),
        );
      }
      expect(store.writes, 0);
      await done.done('DRK-01', 'a', 'turn-a');
      final beforeReplay = store.machine.toMap();
      await expectLater(
        done.done('DRK-01', 'a', 'turn-a'),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.notOccupant,
          ),
        ),
      );
      expect(store.machine.toMap(), beforeReplay);
      store.machine = fixture(occupied: false);
      await expectLater(
        done.done('DRK-01', 'a', 'turn-a'),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.notOccupant,
          ),
        ),
      );
    },
  );

  test('old Done cannot complete a later turn of the same member', () async {
    store.machine = Machine(
      id: 'DRK-01',
      name: 'Bench Press',
      muscleGroup: 'Chest',
      turnDurationSeconds: 300,
      occupant: MachineOccupant(
        memberId: 'a',
        displayName: 'Alice',
        turnId: 'new-a-turn',
        startedAt: now,
      ),
      waiting: const [],
      updatedAt: now,
    );
    await expectLater(
      done.done('DRK-01', 'a', 'turn-a'),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.staleTurn,
        ),
      ),
    );
    expect(store.machine.occupant?.turnId, 'new-a-turn');
    expect(store.writes, 0);
  });

  test('invalid inputs and reused turn ID cannot write', () async {
    for (final (member, turn) in [(' ', 'turn-a'), ('a', ' ')]) {
      await expectLater(
        done.done('DRK-01', member, turn),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.invalidInput,
          ),
        ),
      );
    }
    final reused = DoneQueue(store, createId: () => 'turn-a', clock: () => now);
    await expectLater(
      reused.done('DRK-01', 'a', 'turn-a'),
      throwsA(
        isA<QueueRepositoryException>().having(
          (error) => error.failure,
          'failure',
          QueueRepositoryFailure.invalidInput,
        ),
      ),
    );
    expect(store.writes, 0);
  });

  test(
    'retries reuse generated turn ID and time; missing machine propagates',
    () async {
      store.evaluations = 3;
      await done.done('DRK-01', 'a', 'turn-a');
      expect(idCount, 1);
      expect(store.machine.occupant?.turnId, 'new-turn-1');
      expect(store.machine.occupant?.startedAt, now);
      expect(store.writes, 1);
      await expectLater(
        done.done('MISSING', 'b', 'new-turn-1'),
        throwsA(
          isA<QueueRepositoryException>().having(
            (error) => error.failure,
            'failure',
            QueueRepositoryFailure.machineNotFound,
          ),
        ),
      );
    },
  );
}
