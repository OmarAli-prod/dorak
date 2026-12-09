import '../models/machine.dart';

/// A synchronous, side-effect-free change to one machine. Firestore may invoke
/// this more than once when a transaction conflicts with another client.
typedef MachineTransition = Machine Function(Machine current);

enum QueueRepositoryFailure {
  invalidInput,
  machineNotFound,
  alreadyJoined,
  notWaiting,
  staleEntry,
  notOccupant,
  staleTurn,
  unavailable,
  outOfOrder,
  tooEarly,
  notNext,
}

final class QueueRepositoryException implements Exception {
  const QueueRepositoryException(this.failure, [this.cause]);

  final QueueRepositoryFailure failure;
  final Object? cause;

  @override
  String toString() => 'QueueRepositoryException($failure, $cause)';
}

/// Atomic persistence used by the later Join, Leave and Done domain commands.
abstract interface class QueueRepository {
  Future<void> updateMachine(String machineId, MachineTransition change);
}
