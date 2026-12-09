import 'package:dorak/domain/claim_turn.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/services/line_notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 9, 17);
  Machine m(
    String id, {
    required String on,
    bool claimed = true,
    List<String> waiting = const [],
  }) => Machine(
    id: id,
    name: id == 'DRK-01' ? 'Bench' : 'Squat Rack',
    muscleGroup: 'Legs',
    turnDurationSeconds: 300,
    occupant: MachineOccupant(
      memberId: on,
      displayName: on,
      turnId: 't$on',
      startedAt: t0,
      claimed: claimed,
    ),
    waiting: [
      for (final w in waiting)
        QueueEntry(memberId: w, displayName: w, entryId: 'e$w', joinedAt: t0),
    ],
    updatedAt: t0,
  );

  test('nothing to pin when the member is in no line', () {
    expect(lineStatus([m('DRK-01', on: 'a')], 'me', t0), isNull);
  });

  test('a waiting member sees their place and a countdown to their turn', () {
    final s = lineStatus(
      [
        m('DRK-01', on: 'a', waiting: ['b', 'me']),
      ],
      'me',
      t0,
    )!;
    expect(s.title, '#2 for Bench');
    expect(s.countdownTo, t0.add(const Duration(minutes: 10)));
    expect(s.machineId, 'DRK-01');
  });

  test('a turn to claim outranks every line, with the claim deadline', () {
    final s = lineStatus(
      [
        m('DRK-01', on: 'a', waiting: ['me']),
        m('DRK-05', on: 'me', claimed: false),
      ],
      'me',
      t0,
    )!;
    expect(s.title, 'Your turn on Squat Rack');
    expect(s.body, endsWith('· +1 more'));
    expect(s.countdownTo, t0.add(claimWindow));
  });

  test("a running turn counts down, then says time's up", () {
    final on = [
      m('DRK-01', on: 'me', waiting: ['b']),
    ];
    expect(
      lineStatus(on, 'me', t0)!.countdownTo,
      t0.add(const Duration(minutes: 5)),
    );
    final late = lineStatus(on, 'me', t0.add(const Duration(minutes: 6)))!;
    expect(late.body, "Time's up · 1 waiting");
    expect(late.countdownTo, isNull);
  });
}
