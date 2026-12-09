import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/screens/dashboard_screen.dart';
import 'package:dorak/theme.dart';
import 'package:dorak/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

final _t = DateTime.utc(2026);

Machine _m(
  String id,
  String name, {
  MachineOccupant? on,
  List<QueueEntry> waiting = const [],
}) => Machine(
  id: id,
  name: name,
  muscleGroup: 'Legs',
  turnDurationSeconds: 300,
  occupant: on,
  waiting: waiting,
  updatedAt: _t,
);

MachineOccupant _on(String id) => MachineOccupant(
  memberId: id,
  displayName: id,
  turnId: 't$id',
  startedAt: _t,
);
QueueEntry _w(String id) =>
    QueueEntry(memberId: id, displayName: id, entryId: 'e$id', joinedAt: _t);

void main() {
  testWidgets('search matches names and codes, and says when nothing does', (
    tester,
  ) async {
    final repo = MemoryMachineRepository();
    final list = MachineListProvider(repo);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: list,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const Scaffold(body: DashboardScreen()),
        ),
      ),
    );
    repo.emit(_m('DRK-05', 'Squat Rack'));
    repo.emit(_m('DRK-06', 'Leg Press'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '5');
    await tester.pump();
    expect(find.text('Squat Rack'), findsOneWidget);
    expect(find.text('Leg Press'), findsNothing);

    await tester.enterText(find.byType(TextField), 'leg pr');
    await tester.pump();
    expect(find.text('Leg Press'), findsOneWidget);
    expect(find.text('Squat Rack'), findsNothing);

    await tester.enterText(find.byType(TextField), 'rowing');
    await tester.pump();
    expect(find.text('No machine matches "rowing"'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pump();
    expect(find.text('Squat Rack'), findsOneWidget);
    expect(find.text('Leg Press'), findsOneWidget);

    list.dispose();
    await repo.close();
  });

  testWidgets('a plate keeps its identity and slides when its owner moves up', (
    tester,
  ) async {
    Widget sleeve(Machine m) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: SizedBox(width: 300, child: PlateSleeve(machine: m)),
      ),
    );
    double left(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dx;

    await tester.pumpWidget(
      sleeve(_m('DRK-01', 'Bench', on: _on('a'), waiting: [_w('b'), _w('c')])),
    );
    final before = left('b');

    // "a" finishes: "b" moves onto the machine, "c" moves up.
    await tester.pumpWidget(
      sleeve(_m('DRK-01', 'Bench', on: _on('b'), waiting: [_w('c')])),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('a')), findsNothing);
    expect(left('b'), lessThan(before));
    expect(find.byKey(const ValueKey('c')), findsOneWidget);
  });

  testWidgets('a new plate is threaded on at the open end and slid down', (
    tester,
  ) async {
    Widget sleeve(Machine m) => MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 300, child: PlateSleeve(machine: m)),
        ),
      ),
    );
    double left(String key) => tester.getTopLeft(find.byKey(ValueKey(key))).dx;

    await tester.pumpWidget(sleeve(_m('DRK-01', 'Bench', on: _on('a'))));
    await tester.pumpWidget(
      sleeve(_m('DRK-01', 'Bench', on: _on('a'), waiting: [_w('b')])),
    );
    await tester.pump(const Duration(milliseconds: 16));
    // The painted plate inside the slide (the slide itself stays put).
    final plate = find.descendant(
      of: find.descendant(
        of: find.byKey(const ValueKey('b')),
        matching: find.byType(Transform),
      ),
      matching: find.byType(Container),
    );
    final start = tester.getTopLeft(plate.first).dx;
    expect(start, greaterThan(250)); // near the open end of a 300 px bar
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(plate.first).dx, closeTo(left('b'), 0.5));
    expect(left('b'), lessThan(40)); // landed beside the first plate
  });
}
