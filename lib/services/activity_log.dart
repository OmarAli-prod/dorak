import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'member_identity_service.dart' show MemberIdentityStore;

typedef LoggedTurn = ({
  String machineId,
  String machineName,
  DateTime start,
  DateTime end,
});

/// Turns this member finished with "I'm done" on this phone. Firestore keeps
/// only live queue state, so history lives on the device, like the member ID.
class ActivityLog extends ChangeNotifier {
  final List<LoggedTurn> _turns = [];
  MemberIdentityStore? _store;

  static const _key = 'dorak.activity.v1';
  static const _keep = Duration(days: 60);

  /// Longest a single turn counts for, so a turn left running all evening
  /// does not swamp the week.
  static const longestTurn = Duration(hours: 3);

  List<LoggedTurn> get turns => List.unmodifiable(_turns);

  /// Loads saved turns from [store] and saves every later one to it.
  Future<void> attach(MemberIdentityStore store) async {
    _store = store;
    try {
      final raw = await store.getString(_key);
      if (raw != null) {
        _turns
          ..clear()
          ..addAll([
            for (final e in jsonDecode(raw) as List)
              (
                machineId: e['m'] as String,
                machineName: e['n'] as String,
                start: DateTime.parse(e['s'] as String),
                end: DateTime.parse(e['e'] as String),
              ),
          ]);
      }
    } on Object {
      // ponytail: unreadable history starts fresh; it is a convenience log.
    }
    notifyListeners();
  }

  void record({
    required String machineId,
    required String machineName,
    required DateTime start,
    required DateTime end,
  }) {
    _turns.add((
      machineId: machineId,
      machineName: machineName,
      start: start,
      end: end,
    ));
    final cutoff = end.subtract(_keep);
    _turns.removeWhere((t) => t.end.isBefore(cutoff));
    final saved = jsonEncode([
      for (final t in _turns)
        {
          'm': t.machineId,
          'n': t.machineName,
          's': t.start.toUtc().toIso8601String(),
          'e': t.end.toUtc().toIso8601String(),
        },
    ]);
    _store?.setString(_key, saved).catchError((Object _) {});
    notifyListeners();
  }

  /// Forgets every logged turn, here and in the store.
  void clear() {
    _turns.clear();
    _store?.setString(_key, '[]').catchError((Object _) {});
    notifyListeners();
  }

  /// Local calendar day [daysAgo] days before [now].
  static DateTime day(DateTime now, int daysAgo) =>
      DateTime(now.year, now.month, now.day - daysAgo);

  /// Turns finished on each of the last 7 days, oldest first, today last.
  List<int> perDay(DateTime now) => [
    for (var i = 6; i >= 0; i--)
      _turns.where((t) {
        final d = t.end.toLocal();
        return DateTime(d.year, d.month, d.day) == day(now, i);
      }).length,
  ];

  /// Totals for the last 7 days including today.
  ({int turns, Duration time, String? top}) week(DateTime now) {
    final from = day(now, 6);
    final recent = _turns.where((t) => !t.end.isBefore(from)).toList();
    var time = Duration.zero;
    final counts = <String, int>{};
    for (final t in recent) {
      final d = t.end.difference(t.start);
      time += d.isNegative
          ? Duration.zero
          : (d > longestTurn ? longestTurn : d);
      counts.update(t.machineName, (c) => c + 1, ifAbsent: () => 1);
    }
    String? top;
    for (final e in counts.entries) {
      if (top == null || e.value > counts[top]!) top = e.key;
    }
    return (turns: recent.length, time: time, top: top);
  }
}

/// Set up in main(); tests and the web demo use it in memory.
final activity = ActivityLog();
