import 'package:cloud_firestore/cloud_firestore.dart';

import 'firestore_machine_codec.dart';
import 'queue_repository.dart';

/// Transaction boundary, replaceable in focused repository tests.
abstract interface class MachineTransactionStore {
  Future<void> update(String machineId, MachineTransition change);
}

final class FirestoreQueueRepository implements QueueRepository {
  FirestoreQueueRepository([FirebaseFirestore? firestore])
    : this.withStore(
        FirestoreMachineTransactionStore(
          firestore ?? FirebaseFirestore.instance,
        ),
      );

  FirestoreQueueRepository.withStore(MachineTransactionStore store)
    : _store = store;

  final MachineTransactionStore _store;

  @override
  Future<void> updateMachine(String machineId, MachineTransition change) async {
    if (machineId.trim().isEmpty || machineId.contains('/')) {
      throw const QueueRepositoryException(QueueRepositoryFailure.invalidInput);
    }
    try {
      await _store.update(machineId, (current) {
        final next = change(current);
        if (next.id != current.id) {
          throw const QueueRepositoryException(
            QueueRepositoryFailure.invalidInput,
          );
        }
        return next;
      });
    } on FirebaseException catch (error) {
      throw QueueRepositoryException(QueueRepositoryFailure.unavailable, error);
    }
  }
}

final class FirestoreMachineTransactionStore
    implements MachineTransactionStore {
  FirestoreMachineTransactionStore(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<void> update(String machineId, MachineTransition change) async {
    final document = _firestore.collection('machines').doc(machineId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(document);
      if (!snapshot.exists) {
        throw const QueueRepositoryException(
          QueueRepositoryFailure.machineNotFound,
        );
      }
      final current = decodeFirestoreMachine(snapshot);
      final next = change(current);
      final occupant = next.occupant?.toMap();
      // A new turn is stamped with server time, so wait countdowns never
      // depend on the clock of the phone that started it.
      if (occupant != null &&
          next.occupant!.turnId != current.occupant?.turnId) {
        occupant['startedAt'] = FieldValue.serverTimestamp();
      }
      transaction.update(document, {
        ...next.toMap(),
        'occupant': occupant,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
