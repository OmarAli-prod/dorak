import 'dart:async';

import 'package:dorak/main.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/ui/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

void main() {
  final now = DateTime.utc(2026, 12, 5);
  Machine machine(
    String id,
    String name,
    String group, {
    String? occupantId,
    List<QueueEntry> waiting = const [],
  }) => Machine(
    id: id,
    name: name,
    muscleGroup: group,
    turnDurationSeconds: 300,
    occupant: occupantId == null
        ? null
        : MachineOccupant(
            memberId: occupantId,
            displayName: occupantId == 'me' ? 'Mina' : 'Alice',
            turnId: 'turn-$occupantId',
            startedAt: now,
          ),
    waiting: waiting,
    updatedAt: now,
  );
  QueueEntry entry(String id) => QueueEntry(
    memberId: id,
    displayName: id == 'me' ? 'Mina' : id.toUpperCase(),
    entryId: 'entry-$id',
    joinedAt: now,
  );

  late MemoryMachineRepository machines;
  late MemoryQueueRepository queues;
  late MemberProvider member;
  late MachineListProvider list;

  Widget app(Widget child) => MultiProvider(
    providers: [
      Provider<MachineRepository>.value(value: machines),
      Provider<QueueRepository>.value(value: queues),
      ChangeNotifierProvider<MachineListProvider>.value(value: list),
      ChangeNotifierProvider<MemberProvider>.value(value: member),
    ],
    child: child,
  );

  setUp(() {
    LiveClock.source = () => now; // turns in the fixtures start at `now`
    machines = MemoryMachineRepository();
    queues = MemoryQueueRepository(machines);
    member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    list = MachineListProvider(machines);
  });
  tearDown(() async {
    list.dispose();
    member.dispose();
    await machines.close();
  });

  testWidgets(
    'dashboard shows loading, empty, live counts, wait and local filter',
    (tester) async {
      await tester.pumpWidget(app(const DorakApp()));
      expect(find.byType(Skeleton), findsWidgets);
      machines.emitAll();
      await tester.pump();
      expect(find.text('No machines available yet.'), findsOneWidget);
      machines.emit(machine('DRK-01', 'Bench Press', 'Chest'));
      machines.emit(
        machine(
          'DRK-02',
          'Leg Press',
          'Legs',
          occupantId: 'other',
          waiting: [entry('b')],
        ),
      );
      await tester.pump();
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('Leg Press'), findsOneWidget);
      // The waiting count is read out, not printed: the sleeve shows it.
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(RegExp(r'^Leg Press, Queue, 1 waiting, ~')),
        findsOneWidget,
      );
      semantics.dispose();
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('0'), findsOneWidget);
      expect(find.text('~10 MIN', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Chest').first);
      await tester.pump();
      expect(find.text('Bench Press'), findsOneWidget);
      expect(find.text('Leg Press'), findsNothing);
      expect(machines.documents, hasLength(2));
    },
  );

  testWidgets('dashboard error offers retry and recovers', (tester) async {
    await tester.pumpWidget(app(const DorakApp()));
    machines.all.addError(StateError('denied'));
    await tester.pump();
    expect(find.text('Could not load machines.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    machines.emit(machine('DRK-06', 'Leg Press', 'Legs'));
    await tester.pump();
    expect(find.text('Leg Press'), findsOneWidget);
  });

  testWidgets('detail selects Join, Leave, Done from live identity and state', (
    tester,
  ) async {
    final free = machine('DRK-06', 'Leg Press', 'Legs');
    machines.documents[free.id] = free;
    await member.saveDisplayName('Mina');
    await tester.pumpWidget(
      app(const MaterialApp(home: MachineDetailScreen(machineId: 'DRK-06'))),
    );
    machines.emitOne('DRK-06');
    await tester.pump();
    expect(find.text('Start now'), findsOneWidget);
    await tester.tap(find.text('Start now'));
    await tester.pump();
    expect(find.text("I'm done"), findsOneWidget);
    expect(queues.calls, 1);
    machines.emit(
      machine(
        'DRK-06',
        'Leg Press',
        'Legs',
        occupantId: 'other',
        waiting: [entry('me')],
      ),
    );
    await tester.pump();
    expect(find.text('Leave'), findsOneWidget);
    expect(find.textContaining('You are #1'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.text('Leave the queue?'), findsOneWidget);
    await tester.tap(find.text('Leave queue'));
    await tester.pumpAndSettle();
    expect(find.text('Join queue · ~5 min'), findsOneWidget);
  });

  testWidgets(
    'detail blocks repeated taps while pending and shows backend failure',
    (tester) async {
      machines.documents['DRK-01'] = machine('DRK-01', 'Bench Press', 'Chest');
      await member.saveDisplayName('Mina');
      await tester.pumpWidget(
        app(const MaterialApp(home: MachineDetailScreen(machineId: 'DRK-01'))),
      );
      machines.emitOne('DRK-01');
      await tester.pump();
      queues.pending = Completer<void>();
      await tester.tap(find.text('Start now'));
      await tester.pump();
      expect(queues.calls, 1);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
        isNull,
      );
      queues.failure = const QueueRepositoryException(
        QueueRepositoryFailure.unavailable,
      );
      queues.pending!.complete();
      await tester.pump();
      expect(find.text('Service is unavailable. Try again.'), findsOneWidget);
      expect(find.text('Start now'), findsOneWidget);
    },
  );

  testWidgets('first Join saves a validated name and then joins', (
    tester,
  ) async {
    await member.load();
    machines.documents['DRK-01'] = machine('DRK-01', 'Bench Press', 'Chest');
    await tester.pumpWidget(
      app(const MaterialApp(home: MachineDetailScreen(machineId: 'DRK-01'))),
    );
    machines.emitOne('DRK-01');
    await tester.pump();
    await tester.pump();
    expect(find.text('Set name to join'), findsOneWidget);
    await tester.tap(find.text('Set name to join'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save and join'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name with 1–40 characters.'), findsOneWidget);
    expect(queues.calls, 0);
    await tester.enterText(find.byType(TextField).last, 'Mina');
    await tester.tap(find.text('Save and join'));
    await tester.pumpAndSettle();
    expect(queues.calls, 1);
    expect(find.text("I'm done"), findsOneWidget);
  });

  testWidgets('narrow detail layout keeps the live action visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    machines.documents['DRK-01'] = machine('DRK-01', 'Bench Press', 'Chest');
    await member.saveDisplayName('Mina');
    await tester.pumpWidget(
      app(const MaterialApp(home: MachineDetailScreen(machineId: 'DRK-01'))),
    );
    machines.emitOne('DRK-01');
    await tester.pump();
    expect(find.text('Start now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail missing and error states have retry/back', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(const MaterialApp(home: MachineDetailScreen(machineId: 'MISSING'))),
    );
    machines.emitOne('MISSING');
    await tester.pump();
    expect(find.text('Machine not found.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    machines.controller('MISSING').addError(StateError('offline'));
    await tester.pump();
    expect(find.text('Could not load this machine.'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });
}
