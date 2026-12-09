import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../domain/claim_turn.dart';
import '../domain/machine_code.dart';
import '../domain/wait_estimator.dart';
import '../models/machine.dart';
import 'app_entry.dart';

/// What the pinned notification says. [countdownTo] drives Android's own
/// countdown, so the time stays live without the app updating it.
typedef LineStatus = ({
  String machineId,
  String title,
  String body,
  DateTime? countdownTo,
});

/// The member's most pressing line, or null when they are in none: a turn
/// to claim, then a turn in progress, then the best place in a line.
LineStatus? lineStatus(List<Machine> machines, String memberId, DateTime now) {
  Machine? onIt;
  Machine? best;
  var bestPlace = 1 << 30;
  var lines = 0;
  for (final m in machines) {
    if (m.occupant?.memberId == memberId) {
      lines++;
      onIt = m;
      continue;
    }
    final i = m.waiting.indexWhere((e) => e.memberId == memberId);
    if (i < 0) continue;
    lines++;
    if (i < bestPlace) {
      bestPlace = i;
      best = m;
    }
  }
  final more = lines > 1 ? ' · +${lines - 1} more' : '';
  if (onIt != null) {
    final o = onIt.occupant!;
    if (!o.claimed) {
      return (
        machineId: onIt.id,
        title: 'Your turn on ${onIt.name}',
        body: "Open Dorak and tap I'm here before the time runs out$more",
        countdownTo: o.startedAt.add(claimWindow),
      );
    }
    final ends = o.startedAt.add(Duration(seconds: onIt.turnDurationSeconds));
    final over = !ends.isAfter(now);
    return (
      machineId: onIt.id,
      title: 'On ${onIt.name}',
      body: over
          ? (onIt.waiting.isEmpty
                ? "Time's up. Nobody's waiting$more"
                : "Time's up · ${onIt.waiting.length} waiting$more")
          : 'Your turn ends soon$more',
      countdownTo: over ? null : ends,
    );
  }
  if (best == null) return null;
  final wait = estimateWaitSeconds(best, memberId: memberId, now: now);
  return (
    machineId: best.id,
    title: bestPlace == 0
        ? "You're next for ${best.name}"
        : '#${bestPlace + 1} for ${best.name}',
    body: 'Estimated wait$more',
    countdownTo: now.add(Duration(seconds: wait)),
  );
}

/// The pinned "your line" notification. One at a time, updated in place,
/// silent; tapping it opens the machine.
class LineNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  LineStatus? _shown;
  bool _ready = false;
  static const _id = 7; // any fixed id; only this notification uses it

  Future<void> init() async {
    try {
      _ready =
          await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_stat_dorak'),
            ),
            onDidReceiveNotificationResponse: (response) {
              final id = response.payload;
              if (id != null) {
                requestedMachine.value = '$machineQrPrefix$id';
              }
            },
          ) ??
          false;
    } on Object catch (e) {
      debugPrint('Line notification unavailable: $e');
    }
  }

  /// Shows, refreshes or removes the notification for [status].
  Future<void> show(LineStatus? status) async {
    if (!_ready || status == _shown) return;
    _shown = status;
    try {
      if (status == null) {
        await _plugin.cancel(id: _id);
        return;
      }
      final countdown = status.countdownTo;
      await _plugin.show(
        id: _id,
        title: status.title,
        body: status.body,
        payload: status.machineId,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'line',
            'Your line',
            channelDescription:
                'Your place and wait, pinned while you are in a line',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            silent: true,
            category: AndroidNotificationCategory.status,
            color: const Color(0xFF7CB701),
            showWhen: countdown != null,
            when: countdown?.millisecondsSinceEpoch,
            usesChronometer: countdown != null,
            chronometerCountDown: countdown != null,
          ),
        ),
      );
    } on Object catch (e) {
      debugPrint('Line notification failed: $e');
    }
  }
}

/// Set in main(); tests and the web demo run without it.
LineNotifier? lineNotifier;
