import '../models/machine.dart';
import '../models/queue_entry.dart';
import '../repositories/queue_repository.dart';
import 'queue_command_id.dart';

/// Completes one matching turn and immediately promotes at most one waiter.
Machine doneMachine(
  Machine current, {
  required String memberId,
  required String turnId,
  required String nextTurnId,
  required DateTime at,
}) {
  final occupant = current.occupant;
  if (occupant == null || occupant.memberId != memberId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.notOccupant);
  }
  if (occupant.turnId != turnId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.staleTurn);
  }
  if (current.waiting.isEmpty) {
    return current.withQueue(occupant: null, waiting: const []);
  }
  if (nextTurnId.trim().isEmpty || nextTurnId == turnId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
  }
  final first = current.waiting.first;
  return current.withQueue(
    occupant: MachineOccupant(
      memberId: first.memberId,
      displayName: first.displayName,
      turnId: nextTurnId,
      startedAt: at,
      // They may not be at the machine yet: the turn waits for "I'm here".
      claimed: false,
    ),
    waiting: current.waiting.skip(1).toList(),
  );
}

/// Uses the shared Firestore transaction boundary and stable command values.
final class DoneQueue {
  DoneQueue(
    this._repository, {
    String Function()? createId,
    DateTime Function()? clock,
  }) : _createId = createId ?? generateQueueCommandId,
       _clock = clock ?? DateTime.now;

  final QueueRepository _repository;
  final String Function() _createId;
  final DateTime Function() _clock;

  Future<void> done(String machineId, String memberId, String turnId) async {
    if (memberId.trim().isEmpty || turnId.trim().isEmpty) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    final nextTurnId = _createId();
    if (nextTurnId.trim().isEmpty) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    final at = _clock().toUtc();
    await _repository.updateMachine(
      machineId,
      (current) => doneMachine(
        current,
        memberId: memberId,
        turnId: turnId,
        nextTurnId: nextTurnId,
        at: at,
      ),
    );
  }
}
