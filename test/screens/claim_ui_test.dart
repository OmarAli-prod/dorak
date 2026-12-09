import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/theme.dart';
import 'package:dorak/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 9, 17);
  var now = t0;

  Machine bench({
    required String on,
    bool claimed = false,
    List<String> waiting = const [],
    bool broken = false,
  }) => Machine(
    id: 'DRK-01',
    name: 'Bench',
    muscleGroup: 'Chest',
    turnDurationSeconds: 300,
    occupant: MachineOccupant(
      memberId: on,
      displayName: on.toUpperCase(),
      turnId: 'turn-$on',
      startedAt: t0,
      claimed: claimed,
    ),
    waiting: [
      for (final w in waiting)
        QueueEntry(memberId: w, displayName: w, entryId: 'e$w', joinedAt: t0),
    ],
    updatedAt: t0,
    outOfOrder: broken,
  );

  Future<MemoryMachineRepository> pumpActions(WidgetTester tester) async {
    LiveClock.source = () => now;
    final machines = MemoryMachineRepository();
    final member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    await member.saveDisplayName('Mina');
    addTearDown(member.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<MachineRepository>.value(value: machines),
          Provider<QueueRepository>.value(
            value: MemoryQueueRepository(machines),
          ),
          ChangeNotifierProvider.value(value: member),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const Scaffold(
            body: MachineScope(machineId: 'DRK-01', child: MachineActions()),
          ),
        ),
      ),
    );
    return machines;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Finder button(String text) => find.ancestor(
    of: find.text(text),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  testWidgets("a handed-over turn waits for I'm here", (tester) async {
    now = t0.add(const Duration(seconds: 30));
    final machines = await pumpActions(tester);
    machines.emit(bench(on: 'me', waiting: ['b']));
    await settle(tester);
    expect(find.text("It's your turn. Claim it within 2 min."), findsOneWidget);
    await tester.tap(button("I'm here"));
    await settle(tester);
    expect(machines.documents['DRK-01']!.occupant!.claimed, isTrue);
    expect(find.text('Your 5 min starts now.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await machines.close();
  });

  testWidgets('the next person can take an unclaimed turn after 2 min', (
    tester,
  ) async {
    now = t0.add(const Duration(seconds: 40));
    final machines = await pumpActions(tester);
    machines.emit(bench(on: 'karim', waiting: ['me', 'c']));
    await settle(tester);
    expect(
      find.text('KARIM has 2 min to claim the turn. Then you can take it.'),
      findsOneWidget,
    );

    now = t0.add(const Duration(minutes: 2, seconds: 5));
    machines.emitOne('DRK-01');
    await settle(tester);
    await tester.tap(button("Take the turn · KARIM didn't show"));
    await settle(tester);
    final after = machines.documents['DRK-01']!;
    expect(after.occupant!.memberId, 'me');
    expect(after.waiting.map((e) => e.memberId), ['c']);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await machines.close();
  });

  testWidgets('out of order pauses joining until someone marks it working', (
    tester,
  ) async {
    final machines = await pumpActions(tester);
    machines.emit(bench(on: 'a', claimed: true, broken: true));
    await settle(tester);
    expect(
      find.text('Reported out of order. Joining is paused.'),
      findsOneWidget,
    );
    expect(find.textContaining('Join queue'), findsNothing);
    await tester.tap(button('It works'));
    await settle(tester);
    expect(machines.documents['DRK-01']!.outOfOrder, isFalse);
    expect(find.textContaining('Join queue'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    await machines.close();
  });
}
