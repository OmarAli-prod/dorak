import 'package:dorak/domain/wait_estimator.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 5);
  QueueEntry entry(String member) => QueueEntry(
    memberId: member,
    displayName: member.toUpperCase(),
    entryId: 'entry-$member',
    joinedAt: now,
  );
  Machine machine({
    int duration = 300,
    bool occupied = true,
    List<QueueEntry> waiting = const [],
  }) => Machine(
    id: 'DRK-01',
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: duration,
    occupant: occupied
        ? MachineOccupant(
            memberId: 'a',
            displayName: 'Alice',
            turnId: 'turn-a',
            startedAt: now,
          )
        : null,
    waiting: waiting,
    updatedAt: now,
  );

  test('free machine is immediate for a known or prospective member', () {
    final free = machine(occupied: false);
    expect(estimateWaitSeconds(free), 0);
    expect(estimateWaitSeconds(free, memberId: 'b'), 0);
  });

  test('current occupant has zero wait even with members queued', () {
    final queued = machine(waiting: [entry('b'), entry('c')]);
    expect(estimateWaitSeconds(queued, memberId: 'a'), 0);
  });

  test('occupied machine prospective member waits one full turn', () {
    expect(estimateWaitSeconds(machine()), 300);
    expect(estimateWaitSeconds(machine(), memberId: 'new'), 300);
  });

  test('waiting positions follow the Phase 2 formula', () {
    final queued = machine(waiting: [entry('b'), entry('c'), entry('d')]);
    expect(estimateWaitSeconds(queued, memberId: 'b'), 300);
    expect(estimateWaitSeconds(queued, memberId: 'c'), 600);
    expect(estimateWaitSeconds(queued, memberId: 'd'), 900);
    expect(estimateWaitSeconds(queued, memberId: 'new'), 1200);
    expect(estimateWaitSeconds(queued), 1200);
  });

  test('uses configured duration, not a fixed five minutes', () {
    final queued = machine(duration: 420, waiting: [entry('b'), entry('c')]);
    expect(estimateWaitSeconds(queued, memberId: 'c'), 840);
    expect(estimateWaitSeconds(queued), 1260);
  });

  test('recalculates from each machine snapshot after queue changes', () {
    final before = machine(waiting: [entry('b'), entry('c')]);
    final after = before.withQueue(
      occupant: before.occupant,
      waiting: [entry('c')],
    );
    expect(estimateWaitSeconds(before, memberId: 'c'), 600);
    expect(estimateWaitSeconds(after, memberId: 'c'), 300);
    expect(before.waiting.map((item) => item.memberId), ['b', 'c']);
  });

  test('rejects blank member IDs', () {
    expect(
      () => estimateWaitSeconds(machine(), memberId: ' '),
      throwsFormatException,
    );
  });

  test('counts the current turn down from when it started', () {
    final queued = machine(waiting: [entry('b'), entry('c')]);
    final at = now.add(const Duration(minutes: 2));
    expect(estimateWaitSeconds(queued, memberId: 'b', now: at), 180);
    expect(estimateWaitSeconds(queued, memberId: 'c', now: at), 480);
    expect(estimateWaitSeconds(queued, now: at), 780);
  });

  test(
    'an overrunning turn still reads as busy, and clock skew is clamped',
    () {
      final busy = machine();
      expect(
        estimateWaitSeconds(busy, now: now.add(const Duration(hours: 3))),
        60,
      );
      // A reader whose clock runs behind the server sees the full turn.
      expect(
        estimateWaitSeconds(
          busy,
          now: now.subtract(const Duration(minutes: 9)),
        ),
        300,
      );
    },
  );
}
