import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'models/machine.dart';
import 'providers/app_providers.dart';
import 'providers/machine_list_provider.dart';
import 'providers/member_provider.dart';
import 'providers/read_status.dart';
import 'repositories/firestore_machine_repository.dart' show machinesFromCache;
import 'screens/dashboard_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/settings_screen.dart';
import 'domain/machine_code.dart';
import 'screens/machine_detail_screen.dart' show openMachine;
import 'services/activity_log.dart';
import 'services/app_entry.dart';
import 'services/line_notification.dart';
import 'services/firebase_bootstrap.dart';
import 'services/member_identity_service.dart';
import 'services/push_service.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui/glyphs.dart';
import 'ui/kit.dart';
import 'ui/splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Archivo',
    ], await rootBundle.loadString('assets/fonts/Archivo-OFL.txt'));
  });
  // Saved theme first, so the app never flashes the wrong one.
  await settings.attach(SharedPreferencesMemberIdentityStore());
  await activity.attach(SharedPreferencesMemberIdentityStore());
  lineNotifier = LineNotifier();
  await lineNotifier!.init();
  runApp(const DorakBoot());
  // After runApp: a cold start from a sticker link lands once the shell is up.
  listenForEntries();
}

Future<void> _connect() async {
  await FirebaseBootstrap.initialize();
  // ponytail: anonymous auth only gates Firestore to app clients; real accounts are a later phase.
  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }
  push ??= PushService();
}

/// Connects to Firebase with a visible loading and retryable failure state.
class DorakBoot extends StatefulWidget {
  const DorakBoot({super.key});
  @override
  State<DorakBoot> createState() => _DorakBootState();
}

class _DorakBootState extends State<DorakBoot> {
  late Future<void> _ready = _connect();
  bool _introDone = false;

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snap) {
      final connected =
          snap.connectionState == ConnectionState.done && !snap.hasError;
      // The intro plays to the end even when Firebase is quick, then the
      // app fades in over it.
      final Widget stage = connected && _introDone
          ? const AppProviders(key: ValueKey('app'), child: DorakApp())
          : snap.hasError
          ? KeyedSubtree(
              key: const ValueKey('error'),
              child: _themed(
                Scaffold(
                  body: FeedbackView(
                    glyph: DorakGlyph.alert,
                    title: "Can't reach Dorak",
                    message:
                        'Check your internet connection, then try again. '
                        'Queues need a live connection to stay fair.',
                    action: FilledButton(
                      onPressed: () => setState(() => _ready = _connect()),
                      child: const Text('Try again'),
                    ),
                  ),
                ),
              ),
            )
          : SplashIntro(
              key: const ValueKey('splash'),
              onDone: () => setState(() => _introDone = true),
            );
      return Directionality(
        textDirection: TextDirection.ltr,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: easeOut,
          child: stage,
        ),
      );
    },
  );
}

Widget _themed(Widget home, {GlobalKey<NavigatorState>? navigatorKey}) =>
    ListenableBuilder(
      listenable: settings,
      builder: (context, _) => MaterialApp(
        navigatorKey: navigatorKey,
        title: 'Dorak',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark, amoled: settings.amoled),
        themeMode: settings.themeMode,
        builder: (context, child) => LiveClock(
          child: OfflineBanner(offline: machinesFromCache, child: child!),
        ),
        home: home,
      ),
    );

class DorakApp extends StatelessWidget {
  const DorakApp({
    super.key,
    this.scannerBuilder,
    this.initialIndex = 0,
    this.navigatorKey,
  });

  /// Replaces the camera, for tests and the web demo.
  final ScannerBuilder? scannerBuilder;
  final int initialIndex;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) => _themed(
    HomeShell(scannerBuilder: scannerBuilder, initialIndex: initialIndex),
    navigatorKey: navigatorKey,
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.scannerBuilder, this.initialIndex = 0});
  final ScannerBuilder? scannerBuilder;
  final int initialIndex;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    requestedTab.addListener(_openTab);
    requestedMachine.addListener(_openMachine);
    // A link that arrived before the shell existed (cold start).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _openTab();
      _openMachine();
    });
  }

  @override
  void dispose() {
    requestedTab.removeListener(_openTab);
    requestedMachine.removeListener(_openMachine);
    super.dispose();
  }

  void _openTab() {
    final tab = requestedTab.value;
    if (tab == null || !mounted) return;
    requestedTab.value = null;
    Navigator.of(context).popUntil((r) => r.isFirst);
    _select(tab);
  }

  /// A sticker read by the phone camera, or a tapped line notification.
  /// The payload comes from outside the app: validate before opening.
  void _openMachine() {
    final payload = requestedMachine.value;
    if (payload == null || !mounted) return;
    requestedMachine.value = null;
    final String id;
    try {
      id = parseMachineQrPayload(payload);
    } on FormatException {
      showNotice(
        context,
        "That link isn't a Dorak machine sticker.",
        error: true,
      );
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
    openMachine(context, id);
  }

  static const _destinations = [
    (glyph: DorakGlyph.grid, label: 'Machines'),
    (glyph: DorakGlyph.scanFrame, label: 'Scan'),
    (glyph: DorakGlyph.gear, label: 'Settings'),
    (glyph: DorakGlyph.person, label: 'Profile'),
  ];

  void _select(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final body = IndexedStack(
      index: _index,
      children: [
        DashboardScreen(onScan: () => _select(1)),
        // Camera runs only while the Scan tab is visible.
        _index == 1
            ? ScanScreen(scannerBuilder: widget.scannerBuilder)
            : const SizedBox.shrink(),
        const SettingsScreen(),
        ProfileScreen(onScan: () => _select(1)),
      ],
    );

    if (MediaQuery.sizeOf(context).width >= 700) {
      return TurnWatcher(
        child: Scaffold(
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                groupAlignment: -0.85,
                leading: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Logo(),
                ),
                destinations: [
                  for (final d in _destinations)
                    NavigationRailDestination(
                      icon: Glyph(d.glyph),
                      label: Text(d.label),
                    ),
                ],
              ),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    return TurnWatcher(
      child: Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(icon: Glyph(d.glyph), label: d.label),
          ],
        ),
      ),
    );
  }
}

/// Where [memberId] stands on each machine: 0 on it, n when n-th in line.
Map<String, int> standings(List<Machine> machines, String memberId) => {
  for (final m in machines)
    if (m.occupant?.memberId == memberId)
      m.id: 0
    else if (m.waiting.indexWhere((e) => e.memberId == memberId) case final i
        when i >= 0)
      m.id: i + 1,
};

/// In-app alerts while Dorak is open: the member's turn starts, or they
/// move up a line. Their own joins, leaves and finishes stay silent.
class TurnWatcher extends StatefulWidget {
  const TurnWatcher({super.key, required this.child});
  final Widget child;

  @override
  State<TurnWatcher> createState() => _TurnWatcherState();
}

class _TurnWatcherState extends State<TurnWatcher> {
  MachineListProvider? _list;
  String? _me;
  Map<String, int>? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final list = context.read<MachineListProvider>();
    if (!identical(list, _list)) {
      _list?.removeListener(_check);
      _list = list..addListener(_check);
      _last = null;
    }
    final me = context.watch<MemberProvider>().identity?.memberId;
    if (me != _me) {
      _me = me;
      _last = null;
      if (me != null) push?.register(me);
    }
    _check(announce: false);
  }

  void _check({bool announce = true}) {
    final list = _list, me = _me;
    if (list == null || me == null) return;
    if (list.status == ReadStatus.loading || list.status == ReadStatus.error) {
      return;
    }
    final now = standings(list.machines, me);
    // The pinned notification follows every change, first load included.
    lineNotifier?.show(
      settings.lineNotification
          ? lineStatus(list.machines, me, DateTime.now())
          : null,
    );
    final before = _last;
    _last = now;
    if (before == null || !announce || !mounted) return;
    for (final m in list.machines) {
      final was = before[m.id], at = now[m.id];
      if (was == null || at == null || at >= was) continue;
      // A turn that arrives unclaimed was handed over: say so. Taking a
      // skipped turn yourself arrives claimed and stays quiet.
      if (at == 0 && settings.turnAlerts && !m.occupant!.claimed) {
        if (settings.vibrate) HapticFeedback.vibrate();
        showNotice(
          context,
          "It's your turn on ${m.name}. Tap I'm here within 2 min.",
          glyph: DorakGlyph.bell,
        );
      } else if (at > 0 && settings.queueUpdates) {
        if (settings.vibrate) HapticFeedback.lightImpact();
        showNotice(
          context,
          at == 1 ? "You're next on ${m.name}" : "You're #$at on ${m.name}",
          glyph: DorakGlyph.plate,
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    settings.addListener(_settingsChanged);
  }

  // The notification switch takes effect at once, without a queue change.
  void _settingsChanged() => _check(announce: false);

  @override
  void dispose() {
    _list?.removeListener(_check);
    settings.removeListener(_settingsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Wordmark plate: a green disc with the stamped D.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Dorak',
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: brandGreen,
        shape: BoxShape.circle,
      ),
      child: Container(
        width: size * 0.78,
        height: size * 0.78,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: Plates.light.onGreen.withValues(alpha: 0.35),
            width: size * 0.03,
          ),
        ),
        child: ExcludeSemantics(
          child: Text(
            'D',
            style: stamp(size * 0.5, color: Plates.light.onGreen),
          ),
        ),
      ),
    ),
  );
}
