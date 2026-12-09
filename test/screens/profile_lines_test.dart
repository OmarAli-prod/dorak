import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/profile_screen.dart';
import 'package:dorak/services/activity_log.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

void main() {
  testWidgets(
    "I'm done on a profile line card ends the turn and logs a plate",
    (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final machines = MemoryMachineRepository();
      final queues = MemoryQueueRepository(machines);
      final list = MachineListProvider(machines);
      final member = MemberProvider(
        MemberIdentityService(
          MemoryIdentityStore(),
          createMemberId: () => 'me',
        ),
      );
      await member.saveDisplayName('Mina');
      final start = DateTime.now().subtract(const Duration(minutes: 7));
      machines.documents['DRK-05'] = Machine(
        id: 'DRK-05',
        name: 'Squat Rack',
        muscleGroup: 'Legs',
        turnDurationSeconds: 480,
        occupant: MachineOccupant(
          memberId: 'me',
          displayName: 'Mina',
          turnId: 'turn-me',
          startedAt: start,
        ),
        waiting: [
          QueueEntry(
            memberId: 'b',
            displayName: 'B',
            entryId: 'entry-b',
            joinedAt: start,
          ),
        ],
        updatedAt: start,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<MachineRepository>.value(value: machines),
            Provider<QueueRepository>.value(value: queues),
            ChangeNotifierProvider.value(value: list),
            ChangeNotifierProvider.value(value: member),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            home: const Scaffold(body: ProfileScreen()),
          ),
        ),
      );
      machines.emitAll();
      // Builds the line card, which then subscribes to its own machine.
      await tester.pump();
      machines.emitOne('DRK-05');
      await tester.pump(); // the card starts resizing for its actions
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('On Squat Rack'), findsOneWidget);
      expect(find.text('1 min left in your turn'), findsOneWidget);
      expect(find.textContaining('No turns yet'), findsOneWidget);

      await tester.tap(
        find.ancestor(
          of: find.text("I'm done"),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Turn finished. B is up.'), findsOneWidget);
      expect(machines.documents['DRK-05']!.occupant?.memberId, 'b');
      expect(activity.turns.single.machineName, 'Squat Rack');
      expect(find.textContaining('1 turn · 7 min on machines'), findsOneWidget);
      expect(find.text('Not in a line'), findsOneWidget);

      await tester.pump(const Duration(seconds: 10)); // let the notice time out
      await tester.pumpWidget(const SizedBox());
      list.dispose();
      member.dispose();
      await machines.close();
    },
  );
}
