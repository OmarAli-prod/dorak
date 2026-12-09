import 'package:dorak/main.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/screens/settings_screen.dart';
import 'package:dorak/services/app_entry.dart';
import 'package:dorak/theme.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import '../support/live_fakes.dart';

final _t = DateTime.utc(2026);

Machine _bench({
  String? on,
  List<String> waiting = const [],
  bool claimed = true,
}) => Machine(
  id: 'DRK-01',
  name: 'Bench Press',
  muscleGroup: 'Chest',
  turnDurationSeconds: 300,
  occupant: on == null
      ? null
      : MachineOccupant(
          memberId: on,
          displayName: on,
          turnId: 't$on',
          startedAt: _t,
          claimed: claimed,
        ),
  waiting: [
    for (final id in waiting)
      QueueEntry(memberId: id, displayName: id, entryId: 'e$id', joinedAt: _t),
  ],
  updatedAt: _t,
);

void main() {
  test(
    'settings start empty and survive a restart through the store',
    () async {
      final store = MemoryIdentityStore();
      final first = AppSettings();
      await first.attach(store);
      expect(first.favourites, isEmpty);
      expect(first.themeMode, ThemeMode.system);

      first
        ..setThemeMode(ThemeMode.dark, amoled: true)
        ..setVibrate(false)
        ..setTurnAlerts(false)
        ..toggleFavourite('DRK-03');
      await Future<void>.delayed(Duration.zero);

      final restarted = AppSettings();
      await restarted.attach(store);
      expect(restarted.themeMode, ThemeMode.dark);
      expect(restarted.amoled, isTrue);
      expect(restarted.vibrate, isFalse);
      expect(restarted.turnAlerts, isFalse);
      expect(restarted.queueUpdates, isTrue);
      expect(restarted.favourites, {'DRK-03'});
    },
  );

  test('standings place the member on or in line for each machine', () {
    expect(standings([_bench(on: 'me')], 'me'), {'DRK-01': 0});
    expect(
      standings([
        _bench(on: 'a', waiting: ['b', 'me']),
      ], 'me'),
      {'DRK-01': 2},
    );
    expect(standings([_bench(on: 'a')], 'me'), isEmpty);
  });

  testWidgets('alerts when the member moves up and when their turn starts', (
    tester,
  ) async {
    final machines = MemoryMachineRepository();
    final list = MachineListProvider(machines);
    final member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    await member.load();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<MachineRepository>.value(value: machines),
          Provider<QueueRepository>.value(
            value: MemoryQueueRepository(machines),
          ),
          ChangeNotifierProvider.value(value: list),
          ChangeNotifierProvider.value(value: member),
        ],
        child: const DorakApp(),
      ),
    );

    // Joining a line is the member's own action: no alert.
    machines.emit(_bench(on: 'a', waiting: ['b']));
    await tester.pump();
    machines.emit(_bench(on: 'a', waiting: ['b', 'c', 'me']));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);

    machines.emit(_bench(on: 'a', waiting: ['c', 'me']));
    await tester.pump();
    expect(find.text("You're #2 on Bench Press"), findsOneWidget);

    machines.emit(_bench(on: 'c', waiting: ['me']));
    await tester.pump();
    expect(find.text("You're next on Bench Press"), findsOneWidget);

    // Promoted by Done: the turn arrives unclaimed.
    machines.emit(_bench(on: 'me', claimed: false));
    await tester.pump();
    expect(
      find.text("It's your turn on Bench Press. Tap I'm here within 2 min."),
      findsOneWidget,
    );

    // Switched off: the next promotion stays quiet.
    settings.setTurnAlerts(false);
    machines.emit(_bench(on: 'x', waiting: ['me']));
    await tester.pump();
    ScaffoldMessenger.of(tester.element(find.byType(TurnWatcher)))
        .removeCurrentSnackBar();
    await tester.pump();
    machines.emit(_bench(on: 'me', claimed: false));
    await tester.pump();
    expect(find.textContaining("It's your turn"), findsNothing);
    settings.setTurnAlerts(true);

    await tester.pump(const Duration(seconds: 10)); // let notices time out
    await tester.pumpWidget(const SizedBox());
    list.dispose();
    member.dispose();
    await machines.close();
  });

  testWidgets('favourite checkboxes in Settings visibly toggle', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final machines = MemoryMachineRepository();
    final list = MachineListProvider(machines);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: list,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    machines.emit(_bench());
    await tester.pump();
    final box = find.widgetWithText(CheckboxListTile, 'Bench Press');
    bool checked() => tester.widget<CheckboxListTile>(box).value!;

    expect(checked(), isFalse);
    await tester.tap(box);
    await tester.pump();
    expect(checked(), isTrue);
    await tester.tap(box);
    await tester.pump();
    expect(checked(), isFalse);

    list.dispose();
    await machines.close();
  });

  testWidgets('a sticker link opens its machine; junk is refused', (
    tester,
  ) async {
    final machines = MemoryMachineRepository();
    final list = MachineListProvider(machines);
    final member = MemberProvider(
      MemberIdentityService(MemoryIdentityStore(), createMemberId: () => 'me'),
    );
    await member.load();
    machines.documents['DRK-01'] = _bench();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<MachineRepository>.value(value: machines),
          Provider<QueueRepository>.value(
            value: MemoryQueueRepository(machines),
          ),
          ChangeNotifierProvider.value(value: list),
          ChangeNotifierProvider.value(value: member),
        ],
        child: const DorakApp(),
      ),
    );
    await tester.pump();

    requestedMachine.value = 'https://evil.example/phish';
    await tester.pump();
    expect(
      find.text("That link isn't a Dorak machine sticker."),
      findsOneWidget,
    );
    expect(find.byType(MachineDetailScreen), findsNothing);

    requestedMachine.value = 'dorak:machine:DRK-01';
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MachineDetailScreen), findsOneWidget);
    expect(requestedMachine.value, isNull);

    requestedTab.value = profileTab; // a shortcut, while a machine is open
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MachineDetailScreen), findsNothing);

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    list.dispose();
    member.dispose();
    await machines.close();
  });
}
