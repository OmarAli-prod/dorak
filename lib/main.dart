import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'providers/app_providers.dart';
import 'screens/dashboard_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/settings_screen.dart';
import 'services/firebase_bootstrap.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui/glyphs.dart';
import 'ui/kit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DorakBoot());
}

Future<void> _connect() async {
  await FirebaseBootstrap.initialize();
  // ponytail: anonymous auth only gates Firestore to app clients; real accounts are a later phase.
  if (FirebaseAuth.instance.currentUser == null) {
    await FirebaseAuth.instance.signInAnonymously();
  }
}

/// Connects to Firebase with a visible loading and retryable failure state.
class DorakBoot extends StatefulWidget {
  const DorakBoot({super.key});
  @override
  State<DorakBoot> createState() => _DorakBootState();
}

class _DorakBootState extends State<DorakBoot> {
  late Future<void> _ready = _connect();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.done && !snap.hasError) {
        return const AppProviders(child: DorakApp());
      }
      return _themed(
        Scaffold(
          body: snap.hasError
              ? FeedbackView(
                  glyph: DorakGlyph.alert,
                  title: "Can't reach Dorak",
                  message:
                      'Check your internet connection, then try again. '
                      'Queues need a live connection to stay fair.',
                  action: FilledButton(
                    onPressed: () => setState(() => _ready = _connect()),
                    child: const Text('Try again'),
                  ),
                )
              : const Center(child: Logo(size: 64)),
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
        const ProfileScreen(),
      ],
    );

    if (MediaQuery.sizeOf(context).width >= 700) {
      return Scaffold(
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
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: Glyph(d.glyph), label: d.label),
        ],
      ),
    );
  }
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
