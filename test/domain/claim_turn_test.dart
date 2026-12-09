import 'package:dorak/domain/claim_turn.dart';
import 'package:dorak/domain/done_queue.dart';
import 'package:dorak/domain/join_queue.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/member_identity.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 9, 17);
  QueueEntry entry(String id) =>
      QueueEntry(memberId: id, displayName: id, entryId: 'e$id', joinedAt: t0);
  Machine machine({bool claimed = true, List<String> waiting = const []}) =>
      Machine(
        id: 'DRK-01',
        name: 'Bench',
        muscleGroup: 'Chest',
        turnDurationSeconds: 300,
        occupant: MachineOccupant(
          memberId: 'a',
          displayName: 'A',
          turnId: 'turn-a',
          startedAt: t0,
          claimed: claimed,
        ),
        waiting: [for (final w in waiting) entry(w)],
        updatedAt: t0,
      );
  Matcher fails(QueueRepositoryFailure f) => throwsA(
    isA<QueueRepositoryException>().having((e) => e.failure, 'failure', f),
  );

  test('Done hands the turn over unclaimed', () {
    final after = doneMachine(
      machine(waiting: ['b', 'c']),
      memberId: 'a',
      turnId: 'turn-a',
      nextTurnId: 'turn-b',
      at: t0,
    );
    expect(after.occupant!.memberId, 'b');
    expect(after.occupant!.claimed, isFalse);
  });

  test('claiming restarts the turn clock and is idempotent', () {
    final later = t0.add(const Duration(seconds: 50));
    final claimed = claimMachine(
      machine(claimed: false),
      memberId: 'a',
      turnId: 'turn-a',
      at: later,
    );
    expect(claimed.occupant!.claimed, isTrue);
    expect(claimed.occupant!.startedAt, later);
    expect(
      claimMachine(claimed, memberId: 'a', turnId: 'turn-a', at: t0),
      same(claimed),
    );
    expect(
      () => claimMachine(claimed, memberId: 'b', turnId: 'turn-a', at: t0),
      fails(QueueRepositoryFailure.notOccupant),
    );
  });

  test('only the next person may skip, and only after the window', () {
    final waitingOn = machine(claimed: false, waiting: ['b', 'c']);
    Machine skip(String who, Duration after) => skipNoShow(
      waitingOn,
      memberId: who,
      entryId: 'e$who',
      turnId: 'turn-a',
      nextTurnId: 'turn-$who',
      at: t0.add(after),
    );

    expect(
      () => skip('b', const Duration(seconds: 90)),
      fails(QueueRepositoryFailure.tooEarly),
    );
    expect(() => skip('c', claimWindow), fails(QueueRepositoryFailure.notNext));
    final after = skip('b', claimWindow);
    expect(after.occupant!.memberId, 'b');
    expect(after.occupant!.claimed, isTrue);
    expect(after.waiting.map((e) => e.memberId), ['c']);
    // The no-show is out of the line entirely.
    expect(after.waiting.any((e) => e.memberId == 'a'), isFalse);
    // A claimed turn can never be skipped.
    expect(
      () => skipNoShow(
        machine(waiting: ['b']),
        memberId: 'b',
        entryId: 'eb',
        turnId: 'turn-a',
        nextTurnId: 'turn-b',
        at: t0.add(const Duration(hours: 1)),
      ),
      fails(QueueRepositoryFailure.staleTurn),
    );
  });

  test('out of order blocks joining, keeps the line, and round-trips', () {
    final broken = machine(waiting: ['b']).withOutOfOrder(true);
    expect(broken.status, MachineStatus.outOfOrder);
    expect(broken.waiting.single.memberId, 'b');
    expect(
      () => joinMachine(
        broken,
        const MemberIdentity(memberId: 'z', displayName: 'Z'),
        entryId: 'ez',
        turnId: 'tz',
        at: t0,
      ),
      fails(QueueRepositoryFailure.outOfOrder),
    );
    final map = broken.toMap();
    expect(map['outOfOrder'], isTrue);
    expect(Machine.fromMap('DRK-01', map).outOfOrder, isTrue);
    // Working machines never write the field (old rules stay satisfied).
    expect(machine().toMap().containsKey('outOfOrder'), isFalse);
    expect(machine().toMap()['occupant'].containsKey('claimed'), isFalse);
    expect(
      Machine.fromMap(
        'DRK-01',
        machine(claimed: false).toMap(),
      ).occupant!.claimed,
      isFalse,
    );
  });
}
