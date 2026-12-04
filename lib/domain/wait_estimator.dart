import '../models/machine.dart';

/// Phase 2 estimate in seconds for a member, or for a prospective new member
/// when [memberId] is omitted. It intentionally ignores elapsed turn time.
int estimateWaitSeconds(Machine machine, {String? memberId}) {
  if (memberId != null && memberId.trim().isEmpty) {
    throw const FormatException('memberId must be nonempty');
  }
  if (machine.occupant == null || machine.occupant?.memberId == memberId) {
    return 0;
  }
  final position = memberId == null
      ? -1
      : machine.waiting.indexWhere((entry) => entry.memberId == memberId);
  final ahead = position < 0 ? machine.waiting.length : position;
  return (1 + ahead) * machine.turnDurationSeconds;
}
