import '../models/machine.dart';
import '../repositories/queue_repository.dart';

/// Removes exactly one matching waiting entry while preserving the others.
Machine leaveMachine(
  Machine current, {
  required String memberId,
  required String entryId,
}) {
  final index = current.waiting.indexWhere(
    (entry) => entry.memberId == memberId,
  );
  if (index == -1) {
    throw const QueueRepositoryException(QueueRepositoryFailure.notWaiting);
  }
  if (current.waiting[index].entryId != entryId) {
    throw const QueueRepositoryException(QueueRepositoryFailure.staleEntry);
  }
  return current.withQueue(
    occupant: current.occupant,
    waiting: [
      for (var i = 0; i < current.waiting.length; i++)
        if (i != index) current.waiting[i],
    ],
  );
}

/// Uses the same transaction boundary as Join; no local queue copy is written.
final class LeaveQueue {
  const LeaveQueue(this._repository);

  final QueueRepository _repository;

  Future<void> leave(String machineId, String memberId, String entryId) async {
    if (memberId.trim().isEmpty || entryId.trim().isEmpty) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    await _repository.updateMachine(
      machineId,
      (current) => leaveMachine(current, memberId: memberId, entryId: entryId),
    );
  }
}
