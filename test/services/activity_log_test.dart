import 'package:dorak/services/activity_log.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/live_fakes.dart';

void main() {
  final now = DateTime(2026, 12, 9, 18);

  test('counts turns per day and totals the last 7 days', () {
    final log = ActivityLog();
    void turn(String name, int daysAgo, int minutes) {
      final end = DateTime(2026, 12, 9 - daysAgo, 17);
      log.record(
        machineId: name,
        machineName: name,
        start: end.subtract(Duration(minutes: minutes)),
        end: end,
      );
    }

    turn('Squat Rack', 0, 10);
    turn('Squat Rack', 0, 8);
    turn('Bench Press', 2, 6);
    turn('Squat Rack', 6, 12);
    turn('Leg Press', 9, 5); // older than the window

    expect(log.perDay(now), [1, 0, 0, 0, 1, 0, 2]);
    final week = log.week(now);
    expect(week.turns, 4);
    expect(week.time, const Duration(minutes: 36));
    expect(week.top, 'Squat Rack');
  });

  test('caps a forgotten turn and ignores negative clock skew', () {
    final log = ActivityLog()
      ..record(
        machineId: 'a',
        machineName: 'A',
        start: now.subtract(const Duration(hours: 9)),
        end: now,
      )
      ..record(
        machineId: 'b',
        machineName: 'B',
        start: now.add(const Duration(minutes: 2)),
        end: now,
      );
    expect(log.week(now).time, ActivityLog.longestTurn);
  });

  test('history survives a restart through the store', () async {
    final store = MemoryIdentityStore();
    final first = ActivityLog();
    await first.attach(store);
    first.record(
      machineId: 'DRK-05',
      machineName: 'Squat Rack',
      start: now.subtract(const Duration(minutes: 9)),
      end: now,
    );
    await Future<void>.delayed(Duration.zero);

    final restarted = ActivityLog();
    await restarted.attach(store);
    expect(restarted.turns.single.machineName, 'Squat Rack');
    expect(restarted.week(now).time, const Duration(minutes: 9));
  });
}
