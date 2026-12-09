import '../models/machine.dart';
import '../models/member_identity.dart';
import '../models/queue_entry.dart';
import '../repositories/queue_repository.dart';
import '../services/member_identity_service.dart';
import 'queue_command_id.dart';

/// The only Join state transition. Firestore may evaluate it again on conflict.
Machine joinMachine(
  Machine current,
  MemberIdentity member, {
  required String entryId,
  required String turnId,
  required DateTime at,
}) {
  if (current.outOfOrder) {
    throw const QueueRepositoryException(QueueRepositoryFailure.outOfOrder);
  }
  if (current.occupant?.memberId == member.memberId ||
      current.waiting.any((entry) => entry.memberId == member.memberId)) {
    throw const QueueRepositoryException(QueueRepositoryFailure.alreadyJoined);
  }
  final name = member.displayName!;
  if (current.occupant == null) {
    return current.withQueue(
      occupant: MachineOccupant(
        memberId: member.memberId,
        displayName: name,
        turnId: turnId,
        startedAt: at,
      ),
      waiting: const [],
    );
  }
  return current.withQueue(
    occupant: current.occupant,
    waiting: [
      ...current.waiting,
      QueueEntry(
        memberId: member.memberId,
        displayName: name,
        entryId: entryId,
        joinedAt: at,
      ),
    ],
  );
}

/// Validates inputs and fixes command values before the retried transaction.
final class JoinQueue {
  JoinQueue(
    this._repository, {
    String Function()? createId,
    DateTime Function()? clock,
  }) : _createId = createId ?? generateQueueCommandId,
       _clock = clock ?? DateTime.now;

  final QueueRepository _repository;
  final String Function() _createId;
  final DateTime Function() _clock;

  Future<void> join(String machineId, MemberIdentity member) async {
    if (member.memberId.trim().isEmpty || member.displayName == null) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    late final String name;
    try {
      name = MemberIdentityService.validateDisplayName(member.displayName!);
    } on FormatException {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    final entryId = _createId();
    final turnId = _createId();
    if (entryId.trim().isEmpty || turnId.trim().isEmpty || entryId == turnId) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    final at = _clock().toUtc();
    await _repository.updateMachine(
      machineId,
      (current) => joinMachine(
        current,
        MemberIdentity(memberId: member.memberId, displayName: name),
        entryId: entryId,
        turnId: turnId,
        at: at,
      ),
    );
  }
}
