import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 4, 10);

  Map<String, dynamic> fixture({Object? occupant, List<Object?>? waiting}) => {
    'name': 'Bench Press',
    'muscleGroup': 'Chest',
    'turnDurationSeconds': 300,
    'occupant': occupant,
    'waiting': waiting ?? <Object?>[],
    'updatedAt': now,
  };

  Map<String, dynamic> occupant({String memberId = 'a'}) => {
    'memberId': memberId,
    'displayName': 'Alice',
    'turnId': 'turn-a',
    'startedAt': now,
  };

  Map<String, dynamic> entry(String memberId, String entryId) => {
    'memberId': memberId,
    'displayName': memberId.toUpperCase(),
    'entryId': entryId,
    'joinedAt': now,
  };

  test('round-trips free, busy and queued documents without storing ID', () {
    for (final state in [
      (fixture(), MachineStatus.free),
      (fixture(occupant: occupant()), MachineStatus.busy),
      (
        fixture(
          occupant: occupant(),
          waiting: [entry('b', 'entry-b'), entry('c', 'entry-c')],
        ),
        MachineStatus.queued,
      ),
    ]) {
      final machine = Machine.fromMap('DRK-01', state.$1);
      expect(machine.status, state.$2);
      expect(machine.toMap(), state.$1);
      expect(machine.toMap().containsKey('id'), isFalse);
      expect(Machine.fromMap(machine.id, machine.toMap()).toMap(), state.$1);
    }
  });

  test('preserves queue order and does not expose a mutable waiting list', () {
    final source = [entry('b', 'entry-b'), entry('c', 'entry-c')];
    final machine = Machine.fromMap(
      'DRK-01',
      fixture(occupant: occupant(), waiting: source),
    );
    source.clear();
    expect(machine.waiting.map((e) => e.memberId), ['b', 'c']);
    expect(() => machine.waiting.clear(), throwsUnsupportedError);
  });

  test('supports a repository-provided timestamp codec', () {
    final machine = Machine.fromMap(
      'DRK-01',
      fixture(occupant: occupant(), waiting: [entry('b', 'entry-b')]),
    );
    final encoded = machine.toMap(
      encodeTimestamp: (time) => time.millisecondsSinceEpoch,
    );
    expect(encoded['updatedAt'], now.millisecondsSinceEpoch);
    expect(
      (encoded['occupant'] as Map)['startedAt'],
      now.millisecondsSinceEpoch,
    );
    expect(
      (encoded['waiting'] as List).single['joinedAt'],
      now.millisecondsSinceEpoch,
    );
    final decoded = Machine.fromMap(
      machine.id,
      encoded,
      decodeTimestamp: (value) =>
          DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true),
    );
    expect(decoded.toMap(), machine.toMap());
  });

  test('rejects missing, malformed and inconsistent machine fields', () {
    final invalid = <Map<String, dynamic>>[
      {...fixture(), 'name': '  '},
      {...fixture(), 'muscleGroup': null},
      {...fixture(), 'turnDurationSeconds': 0},
      {...fixture(), 'turnDurationSeconds': 2.5},
      {...fixture(), 'occupant': 'a'},
      {...fixture(), 'waiting': 'b'},
      {
        ...fixture(),
        'waiting': [entry('b', 'entry-b')],
      },
      {...fixture(), 'updatedAt': 'today'},
      {
        ...fixture(occupant: occupant()),
        'waiting': [entry('a', 'entry-a')],
      },
      {
        ...fixture(occupant: occupant()),
        'waiting': [entry('b', 'entry-b'), entry('b', 'entry-c')],
      },
      {
        ...fixture(occupant: occupant()),
        'waiting': [entry('b', 'entry-b'), entry('c', 'entry-b')],
      },
    ];
    for (final data in invalid) {
      expect(() => Machine.fromMap('DRK-01', data), throwsFormatException);
    }
    expect(() => Machine.fromMap(' ', fixture()), throwsFormatException);
  });

  test('rejects malformed occupant and waiting entries', () {
    for (final badOccupant in [
      {...occupant(), 'memberId': ''},
      {...occupant(), 'turnId': null},
      {...occupant(), 'startedAt': 123},
    ]) {
      expect(
        () => Machine.fromMap('DRK-01', fixture(occupant: badOccupant)),
        throwsFormatException,
      );
    }
    for (final badEntry in [
      {...entry('b', 'entry-b'), 'displayName': ''},
      {...entry('b', 'entry-b'), 'entryId': null},
      {...entry('b', 'entry-b'), 'joinedAt': 'today'},
      123,
    ]) {
      expect(
        () => Machine.fromMap(
          'DRK-01',
          fixture(occupant: occupant(), waiting: [badEntry]),
        ),
        throwsFormatException,
      );
    }
  });

  test('constructors enforce the same invariants', () {
    expect(
      () => Machine(
        id: 'DRK-01',
        name: 'Bench Press',
        muscleGroup: 'Chest',
        turnDurationSeconds: 300,
        occupant: null,
        waiting: [
          QueueEntry(
            memberId: 'b',
            displayName: 'Bob',
            entryId: 'entry-b',
            joinedAt: now,
          ),
        ],
        updatedAt: now,
      ),
      throwsFormatException,
    );
    expect(
      () => MachineOccupant(
        memberId: 'a',
        displayName: ' ',
        turnId: 'turn-a',
        startedAt: now,
      ),
      throwsFormatException,
    );
  });
}
