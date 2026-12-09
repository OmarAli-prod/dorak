// Web demo of the Dorak UI with in-memory data and a simulated scanner.
// Not shipped in the app. Build: flutter build web -t demo/main.dart
//
// Query parameters:
//   theme=dark|light|amoled force a theme
//   slow=N                  stretch animations N times (capture aid)
//   state=loading|error|empty   dashboard read state
//   tab=0..3                start tab
//   offline=1               show the offline banner
//   scene=scan-wrong|scan-unknown|scan-ok|detail|detail-waiting|join|live|detail-live|profile|splash
import 'dart:async';

import 'package:dorak/main.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/models/queue_entry.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/providers/qr_provider.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart'
    show machinesFromCache;
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/services/activity_log.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:dorak/settings.dart';
import 'package:dorak/ui/splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:provider/provider.dart';

const me = 'demo-me';
final _t0 = DateTime.utc(2026, 12, 9, 17);

QueueEntry _w(String id, String name) => QueueEntry(
  memberId: id,
  displayName: name,
  entryId: 'e-$id',
  joinedAt: _t0,
);

MachineOccupant _on(String id, String name) => MachineOccupant(
  memberId: id,
  displayName: name,
  turnId: 't-$id',
  startedAt: _t0,
);

Machine _m(
  String id,
  String name,
  String group,
  int sec, {
  MachineOccupant? on,
  List<QueueEntry> waiting = const [],
}) => Machine(
  id: id,
  name: name,
  muscleGroup: group,
  turnDurationSeconds: sec,
  occupant: on,
  waiting: waiting,
  updatedAt: _t0,
);

List<Machine> seed({bool meWaiting = false, bool meOn = false}) => [
  _m(
    'DRK-01',
    'Bench Press',
    'Chest',
    360,
    on: _on('k', 'Karim'),
    waiting: [
      _w('m', 'Mona'),
      _w('y', 'Youssef'),
      if (meWaiting) _w(me, 'Omar'),
      _w('h', 'Hana'),
    ],
  ),
  _m('DRK-02', 'Incline Press', 'Chest', 360),
  _m('DRK-03', 'Lat Pulldown', 'Back', 300, on: _on('s', 'Salma')),
  _m('DRK-04', 'Seated Row', 'Back', 300, on: meOn ? _on(me, 'Omar') : null),
  _m(
    'DRK-05',
    'Squat Rack',
    'Legs',
    480,
    on: _on('a', 'Adham'),
    waiting: [_w('n', 'Nour'), _w('z', 'Ziad')],
  ),
  _m('DRK-06', 'Leg Press', 'Legs', 360),
  _m('DRK-07', 'Shoulder Press', 'Shoulders', 300, on: _on('l', 'Laila')),
  _m('DRK-08', 'Cable Station', 'Arms', 300).withOutOfOrder(true),
  _m(
    'DRK-09',
    'Treadmill 1',
    'Cardio',
    900,
    on: _on('o', 'Omar S.'),
    waiting: [_w('r', 'Rana')],
  ),
  _m('DRK-10', 'Treadmill 2', 'Cardio', 900),
];

final class DemoRepo implements MachineRepository, QueueRepository {
  DemoRepo(List<Machine> machines, {this.mode}) {
    for (final m in machines) {
      docs[m.id] = m;
    }
  }
  final String? mode;
  final docs = <String, Machine>{};
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Machine>> watchMachines() async* {
    if (mode == 'loading') {
      await Completer<void>().future;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mode == 'error') throw StateError('offline');
    yield mode == 'empty' ? const [] : docs.values.toList();
    await for (final _ in _changes.stream) {
      yield docs.values.toList();
    }
  }

  @override
  Stream<Machine?> watchMachine(String id) async* {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    yield docs[id];
    await for (final _ in _changes.stream) {
      yield docs[id];
    }
  }

  @override
  Future<List<Machine>> getMachines() async => docs.values.toList();

  @override
  Future<Machine?> getMachine(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return docs[id];
  }

  @override
  Future<void> seedMissingMachines() async {}

  /// Applies a change immediately, as if another member did it.
  void apply(String id, MachineTransition change) {
    docs[id] = change(docs[id]!);
    _changes.add(null);
  }

  @override
  Future<void> updateMachine(String id, MachineTransition change) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    docs[id] = change(docs[id]!);
    _changes.add(null);
  }
}

final class MemoryStore implements MemberIdentityStore {
  MemoryStore(this.values);
  final Map<String, String> values;
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async => values[key] = value;
}

/// Stands in for the camera: dark textured field; scenes push payloads.
class FakeCamera extends StatefulWidget {
  const FakeCamera({super.key, required this.onCode, this.payload});
  final ValueChanged<String> onCode;
  final String? payload;
  @override
  State<FakeCamera> createState() => _FakeCameraState();
}

class _FakeCameraState extends State<FakeCamera> {
  @override
  void initState() {
    super.initState();
    if (widget.payload != null) {
      Timer(
        const Duration(milliseconds: 900),
        () => widget.onCode(widget.payload!),
      );
    }
  }

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        colors: [Color(0xFF4A4F49), Color(0xFF1C1F1C)],
        radius: 0.9,
      ),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final q = Uri.base.queryParameters;
  final scene = q['scene'];
  settings.themeMode = switch (q['theme']) {
    'dark' || 'amoled' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };
  settings.amoled = q['theme'] == 'amoled';
  settings.favourites.addAll(['DRK-01', 'DRK-05']);
  settings.recentMachines.addAll(['DRK-05', 'DRK-01']);
  // offline=1 shows the stale-queue banner as if Firestore served the cache.
  machinesFromCache.value = q['offline'] == '1';
  if (scene == 'profile') {
    // A believable week of finished turns for the profile's plate chart.
    final today = DateTime.now();
    for (final (daysAgo, name, minutes) in const [
      (6, 'Bench Press', 6),
      (6, 'Lat Pulldown', 5),
      (4, 'Squat Rack', 9),
      (4, 'Squat Rack', 8),
      (4, 'Leg Press', 6),
      (3, 'Treadmill 1', 15),
      (1, 'Squat Rack', 8),
      (1, 'Squat Rack', 9),
      (1, 'Bench Press', 6),
      (1, 'Seated Row', 5),
      (0, 'Squat Rack', 7),
    ]) {
      final end = DateTime(today.year, today.month, today.day - daysAgo, 17);
      activity.record(
        machineId: name,
        machineName: name,
        start: end.subtract(Duration(minutes: minutes)),
        end: end,
      );
    }
  }
  // Capture aid: slow=N stretches every animation N times and spaces the
  // simulated gym events so mid-motion frames can be screenshotted.
  final slow = double.tryParse(q['slow'] ?? '') ?? 1;
  timeDilation = slow;
  final repo = DemoRepo(
    seed(
      meWaiting: scene == 'detail-waiting' || scene == 'profile',
      meOn: scene == 'profile',
    ),
    mode: q['state'],
  );
  final store = MemoryStore({
    'dorak.member.id.v1': me,
    if (scene != 'join') 'dorak.member.displayName.v1': 'Omar',
  });
  final identity = MemberIdentityService(store, createMemberId: () => me);
  final payload = switch (scene) {
    'scan-wrong' => 'https://example.com/menu',
    'scan-unknown' => 'dorak:machine:DRK-99',
    'scan-ok' => 'dorak:machine:DRK-05',
    _ => null,
  };
  final nav = GlobalKey<NavigatorState>();
  final tab =
      int.tryParse(q['tab'] ?? '') ??
      (scene != null && scene.startsWith('scan') || scene == 'code-error'
          ? 1
          : scene == 'profile'
          ? 3
          : 0);

  if (scene == 'splash') {
    // The cold-start intro on its own; reload the page to replay.
    runApp(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SplashIntro(),
      ),
    );
    return;
  }

  // Simulated Android status bar (24dp) and gesture bar (16dp) insets.
  const insets = EdgeInsets.only(top: 24, bottom: 16);
  runApp(
    Builder(
      builder: (context) {
        final view = View.of(context);
        final base = MediaQueryData.fromView(view);
        return MediaQuery(
          data: base.copyWith(padding: insets, viewPadding: insets),
          child: MultiProvider(
            providers: [
              Provider<MachineRepository>.value(value: repo),
              Provider<QueueRepository>.value(value: repo),
              Provider<MemberIdentityService>.value(value: identity),
              ChangeNotifierProvider(create: (_) => MemberProvider(identity)),
              ChangeNotifierProvider(create: (_) => QrProvider(repo)),
              ChangeNotifierProvider(create: (_) => MachineListProvider(repo)),
            ],
            child: DorakApp(
              initialIndex: tab,
              navigatorKey: nav,
              scannerBuilder: (context, onCode, onError) =>
                  FakeCamera(onCode: onCode, payload: payload),
            ),
          ),
        );
      },
    ),
  );

  if (scene == 'live' || scene == 'detail-live') {
    _simulateGym(repo, every: Duration(milliseconds: (2500 * slow).round()));
  }
  if (scene == 'detail-live') {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const MachineDetailScreen(machineId: 'DRK-01'),
      ),
    );
  }
  if (scene == 'detail' || scene == 'detail-waiting' || scene == 'join') {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final id = scene == 'join' ? 'DRK-05' : 'DRK-01';
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => MachineDetailScreen(machineId: id),
      ),
    );
  }
}

/// Other members using the gym: every 2.5 s someone finishes, joins or
/// leaves, so the plate sleeves can be watched sliding.
void _simulateGym(DemoRepo repo, {required Duration every}) {
  const names = ['Farida', 'Tarek', 'Malak', 'Hassan', 'Jana', 'Seif', 'Dina'];
  var n = 0;
  String next() => names[n++ % names.length];
  Machine finish(Machine m) => m.waiting.isEmpty
      ? m.withQueue(occupant: null, waiting: const [])
      : m.withQueue(
          occupant: _on(m.waiting.first.memberId, m.waiting.first.displayName),
          waiting: m.waiting.skip(1).toList(),
        );
  Machine join(Machine m) {
    final name = next();
    final id = 'sim-$n';
    return m.occupant == null
        ? m.withQueue(occupant: _on(id, name), waiting: const [])
        : m.withQueue(
            occupant: m.occupant,
            waiting: [...m.waiting, _w(id, name)],
          );
  }

  final steps = <void Function()>[
    () => repo.apply('DRK-01', finish),
    () => repo.apply('DRK-02', join),
    () => repo.apply('DRK-05', join),
    () => repo.apply('DRK-01', join),
    () => repo.apply('DRK-03', finish),
    () => repo.apply('DRK-05', finish),
    () => repo.apply('DRK-02', join),
    () => repo.apply('DRK-01', join),
  ];
  var i = 0;
  Timer.periodic(every, (_) => steps[i++ % steps.length]());
}
