import 'package:flutter/material.dart';

import 'services/member_identity_service.dart' show MemberIdentityStore;

/// App preferences. Saved on the device once [attach] gives it a store;
/// tests and the web demo run without one and keep values in memory.
class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;

  /// True-black dark theme for OLED screens; only applies while dark.
  bool amoled = false;
  bool turnAlerts = true;
  bool queueUpdates = true;

  /// Pins the member's place and wait in the notification shade.
  bool lineNotification = true;
  bool vibrate = true;
  final Set<String> favourites = {};

  /// Machines opened most recently, newest first, for quick code entry.
  final List<String> recentMachines = [];
  static const _recentLimit = 4;

  MemberIdentityStore? _store;
  static const _prefix = 'dorak.settings.';

  /// Loads saved values from [store] and saves every later change to it.
  /// A store that fails to read leaves the defaults in place.
  Future<void> attach(MemberIdentityStore store) async {
    _store = store;
    try {
      Future<String?> read(String key) => store.getString('$_prefix$key');
      bool flag(String? v, bool fallback) => v == null ? fallback : v == 'true';
      final mode = await read('themeMode');
      themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ThemeMode.system,
      );
      amoled = flag(await read('amoled'), false);
      turnAlerts = flag(await read('turnAlerts'), true);
      queueUpdates = flag(await read('queueUpdates'), true);
      lineNotification = flag(await read('lineNotification'), true);
      vibrate = flag(await read('vibrate'), true);
      final saved = await read('favourites');
      favourites
        ..clear()
        ..addAll((saved ?? '').split(',').where((id) => id.isNotEmpty));
      final recent = await read('recentMachines');
      recentMachines
        ..clear()
        ..addAll((recent ?? '').split(',').where((id) => id.isNotEmpty));
    } on Object {
      // ponytail: unreadable preferences fall back to defaults; nothing to recover.
    }
    notifyListeners();
  }

  void _save(String key, String value) {
    // Fire and forget: a failed write only loses the preference.
    _store?.setString('$_prefix$key', value).catchError((Object _) {});
  }

  void setThemeMode(ThemeMode mode, {bool amoled = false}) {
    themeMode = mode;
    this.amoled = amoled;
    _save('themeMode', mode.name);
    _save('amoled', '$amoled');
    notifyListeners();
  }

  void setTurnAlerts(bool v) {
    turnAlerts = v;
    _save('turnAlerts', '$v');
    notifyListeners();
  }

  void setQueueUpdates(bool v) {
    queueUpdates = v;
    _save('queueUpdates', '$v');
    notifyListeners();
  }

  void setLineNotification(bool v) {
    lineNotification = v;
    _save('lineNotification', '$v');
    notifyListeners();
  }

  void setVibrate(bool v) {
    vibrate = v;
    _save('vibrate', '$v');
    notifyListeners();
  }

  /// Remembers [machineId] as just opened. Quietly, without a rebuild:
  /// the list is only read when the code sheet opens.
  void rememberMachine(String machineId) {
    recentMachines
      ..remove(machineId)
      ..insert(0, machineId);
    if (recentMachines.length > _recentLimit) recentMachines.removeLast();
    _save('recentMachines', recentMachines.join(','));
  }

  void toggleFavourite(String machineId) {
    if (!favourites.remove(machineId)) favourites.add(machineId);
    _save('favourites', favourites.join(','));
    notifyListeners();
  }
}

final settings = AppSettings();
