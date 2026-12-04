import 'package:flutter/material.dart';

class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;
  bool turnAlerts = true;
  bool queueUpdates = true;
  bool vibrate = true;
  final Set<String> favourites = {'DRK-01', 'DRK-05'};

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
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
