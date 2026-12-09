import '../models/machine.dart';
import '../models/queue_entry.dart';
import '../repositories/queue_repository.dart';
import 'queue_command_id.dart';

/// How long a member promoted from the line has to tap "I'm here" before the
/// next person may take the turn.
const claimWindow = Duration(minutes: 2);

/// The promoted member confirms they are at the machine. Their turn clock
/// restarts from now (the repository stamps server time).
Machine claimMachine(
  Machine current, {
  required String memberId,
  required String turnId,
  required DateTime at,
}) {
  final occupant = current.occupant;
  if (occupant == null || occupant.memberId != memberId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.notOccupant);
  }
  if (occupant.turnId != turnId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.staleTurn);
  }
  if (occupant.claimed) return current;
  return current.withQueue(
    occupant: MachineOccupant(
      memberId: occupant.memberId,
      displayName: occupant.displayName,
      turnId: occupant.turnId,
      startedAt: at,
    ),
    waiting: current.waiting,
  );
}

/// The next person in line takes a turn its owner never claimed. Only the
/// first waiter may do it, and only after [claimWindow]; the no-show loses
/// their place.
Machine skipNoShow(
  Machine current, {
  required String memberId,
  required String entryId,
  required String turnId,
  required String nextTurnId,
  required DateTime at,
}) {
  final occupant = current.occupant;
  if (occupant == null || occupant.claimed || occupant.turnId != turnId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.staleTurn);
  }
  if (at.difference(occupant.startedAt) < claimWindow) {
    throw const QueueRepositoryException(QueueRepositoryFailure.tooEarly);
  }
  final next = current.waiting.isEmpty ? null : current.waiting.first;
  if (next == null || next.memberId != memberId || next.entryId != entryId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.notNext);
  }
  if (nextTurnId.trim().isEmpty || nextTurnId == turnId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
  }
  return current.withQueue(
    occupant: MachineOccupant(
      memberId: next.memberId,
      displayName: next.displayName,
      turnId: nextTurnId,
      startedAt: at,
    ),
    waiting: current.waiting.skip(1).toList(),
  );
}

/// Claim and skip through the shared transaction boundary.
final class ClaimTurn {
  ClaimTurn(
    this._repository, {
    String Function()? createId,
    DateTime Function()? clock,
  }) : _createId = createId ?? generateQueueCommandId,
       _clock = clock ?? DateTime.now;

  final QueueRepository _repository;
  final String Function() _createId;
  final DateTime Function() _clock;

  Future<void> claim(String machineId, String memberId, String turnId) {
    final at = _clock().toUtc();
    return _repository.updateMachine(
      machineId,
      (current) =>
          claimMachine(current, memberId: memberId, turnId: turnId, at: at),
    );
  }

  Future<void> skip(
    String machineId,
    String memberId,
    String entryId,
    String turnId,
  ) {
    final at = _clock().toUtc();
    final nextTurnId = _createId();
    return _repository.updateMachine(
      machineId,
      (current) => skipNoShow(
        current,
        memberId: memberId,
        entryId: entryId,
        turnId: turnId,
        nextTurnId: nextTurnId,
        at: at,
      ),
    );
  }

  /// Reports the machine broken, or working again. Queue state is kept so
  /// nobody loses their place over a false report.
  Future<void> setOutOfOrder(String machineId, bool value) => _repository
      .updateMachine(machineId, (current) => current.withOutOfOrder(value));
}
