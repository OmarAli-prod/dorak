import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/dashboard_screen.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/services/activity_log.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/settings.dart';
import 'package:dorak/theme.dart';
import 'package:dorak/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

final _now = DateTime.utc(2026, 12, 9, 17);

Machine _m(
  String id,
  String name, {
  String? on,
  Duration ago = Duration.zero,
  List<String> waiting = const [],
  int turn = 300,
}) => Machine(
  id: id,
  name: name,
  muscleGroup: 'Legs',
  turnDurationSeconds: turn,
  occupant: on == null
      ? null
      : MachineOccupant(
          memberId: on,
          displayName: on,
          turnId: 't$on',
          startedAt: _now.subtract(ago),
        ),
  waiting: [
    for (final w in waiting)
      QueueEntry(memberId: w, displayName: w, entryId: 'e$w', joinedAt: _now),
  ],
  updatedAt: _now,
);

void main() {
  late MemoryMachineRepository machines;
  late MachineListProvider list;
  late MemberProvider member;

  setUp(() async {
    LiveClock.source = () => _now;
    machines = MemoryMachineRepository();
    list = MachineListProvider(machines);
    member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    await member.saveDisplayName('Mina');
  });
  tearDown(() async {
    list.dispose();
    member.dispose();
    await machines.close();
  });

  Widget app(Widget home) => MultiProvider(
    providers: [
      Provider<MachineRepository>.value(value: machines),
      Provider<QueueRepository>.value(value: MemoryQueueRepository(machines)),
      ChangeNotifierProvider.value(value: list),
      ChangeNotifierProvider.value(value: member),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: home),
    ),
  );

  testWidgets('pinned strip shows own lines; sort puts shortest wait first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const DashboardScreen()));
    machines.emit(_m('DRK-01', 'Bench', on: 'a', waiting: ['b', 'me']));
    machines.emit(
      _m(
        'DRK-02',
        'Cable',
        on: 'me',
        ago: const Duration(minutes: 7),
        waiting: ['c'],
      ),
    );
    machines.emit(_m('DRK-03', 'Abductor'));
    await tester.pump();

    expect(
      find.text('#2 for Bench · ~10 min', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.text('On Cable · Time is up · 1 waiting', findRichText: true),
      findsOneWidget,
    );

    // Reading order in the grid: row first, then column.
    double top(String name) {
      final at = tester.getTopLeft(
        find.descendant(
          of: find.byType(MachineCard),
          matching: find.text(name),
        ),
      );
      return at.dy * 10000 + at.dx;
    }

    // Default order is the list order: Bench before Abductor.
    expect(top('Bench'), lessThan(top('Abductor')));
    await tester.tap(find.text('Shortest wait'));
    await tester.pump();
    // Free Abductor (no wait) now leads; Bench (~10 min) comes last.
    expect(top('Abductor'), lessThan(top('Cable')));
    expect(top('Cable'), lessThan(top('Bench')));

    await tester.pump(const Duration(seconds: 1)); // let card motion finish
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an overrunning turn nudges when someone is waiting', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const MachineScope(machineId: 'DRK-02', child: MachineActions())),
    );
    machines.emit(
      _m(
        'DRK-02',
        'Cable',
        on: 'me',
        ago: const Duration(minutes: 9),
        waiting: ['c', 'd'],
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Your 5 min is up · 2 waiting'), findsOneWidget);

    machines.emit(
      _m('DRK-02', 'Cable', on: 'me', ago: const Duration(minutes: 9)),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Your 5 min is up. No one's waiting."), findsOneWidget);
  });

  testWidgets('offline banner waits out the start-up cache, then shows', (
    tester,
  ) async {
    final offline = ValueNotifier(false);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: OfflineBanner(offline: offline, child: const Scaffold()),
      ),
    );
    offline.value = true;
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Offline.'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Offline.'), findsOneWidget);
    offline.value = false;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Offline.'), findsNothing);
  });

  test(
    'recent machines keep the newest four, without repeats, and persist',
    () async {
      final store = MemoryIdentityStore();
      final s = AppSettings();
      await s.attach(store);
      for (final id in ['A', 'B', 'C', 'D', 'B', 'E']) {
        s.rememberMachine(id);
      }
      expect(s.recentMachines, ['E', 'B', 'D', 'C']);
      await Future<void>.delayed(Duration.zero);
      final restarted = AppSettings();
      await restarted.attach(store);
      expect(restarted.recentMachines, ['E', 'B', 'D', 'C']);
    },
  );

  test('clearing activity empties the log and the store', () async {
    final store = MemoryIdentityStore();
    final log = ActivityLog();
    await log.attach(store);
    log.record(machineId: 'a', machineName: 'A', start: _now, end: _now);
    log.clear();
    expect(log.turns, isEmpty);
    await Future<void>.delayed(Duration.zero);
    final restarted = ActivityLog();
    await restarted.attach(store);
    expect(restarted.turns, isEmpty);
  });
}
