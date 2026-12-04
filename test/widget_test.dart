import 'package:dorak/data/mock_data.dart' as mock;
import 'package:dorak/main.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'support/live_fakes.dart';

void main() {
  test('queue: join, wait estimate, done promotes next', () {
    final machine = mock.machineById('drk-01')!;
    final before = machine.queue.length;
    machine.join(mock.kMe);
    expect(machine.queue.last, mock.kMe);
    expect(
      machine.waitFor(before),
      machine.currentRemaining + before * machine.turnMinutes,
    );
    machine.leave(mock.kMe);
    expect(machine.queue.length, before);
    final next = machine.queue.first;
    machine.done();
    expect(machine.currentUser, next);
    expect(machine.currentRemaining, machine.turnMinutes);
  });

  testWidgets('dashboard renders live machine and opens its detail', (
    tester,
  ) async {
    final machines = MemoryMachineRepository();
    final queues = MemoryQueueRepository(machines);
    final list = MachineListProvider(machines);
    final member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    await member.saveDisplayName('Mina');
    final machine = Machine(
      id: 'DRK-06',
      name: 'Leg Press',
      muscleGroup: 'Legs',
      turnDurationSeconds: 360,
      occupant: null,
      waiting: const [],
      updatedAt: DateTime.utc(2026, 12, 5),
    );
    machines.documents[machine.id] = machine;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<MachineRepository>.value(value: machines),
          Provider<QueueRepository>.value(value: queues),
          ChangeNotifierProvider<MachineListProvider>.value(value: list),
          ChangeNotifierProvider<MemberProvider>.value(value: member),
        ],
        child: const DorakApp(),
      ),
    );
    machines.emitAll();
    await tester.pump();
    expect(find.text('Dorak'), findsOneWidget);
    await tester.tap(find.text('Leg Press'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    machines.emitOne(machine.id);
    await tester.pump();
    expect(find.text('Start now'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    list.dispose();
    member.dispose();
    await machines.close();
  });
}
