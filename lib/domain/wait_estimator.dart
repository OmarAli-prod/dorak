import 'dart:math' as math;

import '../models/machine.dart';

/// Estimated wait in seconds for a member, or for a prospective new member
/// when [memberId] is omitted.
///
/// With [now], the current turn counts down from its server-stamped
/// `startedAt`; a turn running over its slot still counts as up to one more
/// minute, so a busy machine never reads as "no wait". Without [now] the
/// current turn counts in full.
int estimateWaitSeconds(Machine machine, {String? memberId, DateTime? now}) {
  if (memberId != null && memberId.trim().isEmpty) {
    throw const FormatException('memberId must be nonempty');
  }
  final occupant = machine.occupant;
  if (occupant == null || occupant.memberId == memberId) return 0;
  final position = memberId == null
      ? -1
      : machine.waiting.indexWhere((entry) => entry.memberId == memberId);
  final ahead = position < 0 ? machine.waiting.length : position;
  final turn = machine.turnDurationSeconds;
  final elapsed = now == null
      ? 0
      : now.difference(occupant.startedAt).inSeconds.clamp(0, turn);
  final current = math.max(turn - elapsed, math.min(60, turn));
  return current + ahead * turn;
}
