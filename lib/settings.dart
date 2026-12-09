import 'package:flutter/material.dart';

class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;

  /// True-black dark theme for OLED screens; only applies while dark.
  bool amoled = false;
  bool turnAlerts = true;
  bool queueUpdates = true;
  bool vibrate = true;
  final Set<String> favourites = {'DRK-01', 'DRK-05'};

  void setThemeMode(ThemeMode mode, {bool amoled = false}) {
    themeMode = mode;
    this.amoled = amoled;
    notifyListeners();
  }

  void setTurnAlerts(bool v) {
    turnAlerts = v;
    notifyListeners();
  }

  void setQueueUpdates(bool v) {
    queueUpdates = v;
    notifyListeners();
  }

  void setVibrate(bool v) {
    vibrate = v;
    notifyListeners();
  }

  void toggleFavourite(String machineId) {
    if (!favourites.remove(machineId)) favourites.add(machineId);
    notifyListeners();
  }
}

final settings = AppSettings();
