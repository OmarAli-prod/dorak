import 'package:cloud_firestore/cloud_firestore.dart';

import '../data/machine_seeds.dart';
import '../models/machine.dart';
import 'machine_repository.dart';

/// Isolates Firestore's document API for repository tests and later adapters.
abstract interface class MachineDocumentStore {
  Stream<List<Machine>> watchAll();
  Stream<Machine?> watchOne(String id);
  Future<List<Machine>> getAll();
  Future<Machine?> getOne(String id);
  Future<void> putIfAbsent(Machine machine);
}

final class FirestoreMachineRepository implements MachineRepository {
  FirestoreMachineRepository([FirebaseFirestore? firestore])
    : this.withStore(
        FirestoreMachineDocumentStore(firestore ?? FirebaseFirestore.instance),
      );

  FirestoreMachineRepository.withStore(MachineDocumentStore store)
    : _store = store;

  final MachineDocumentStore _store;

  @override
  Stream<List<Machine>> watchMachines() => _store.watchAll();

  @override
  Stream<Machine?> watchMachine(String machineId) =>
      _store.watchOne(_validId(machineId));

  @override
  Future<List<Machine>> getMachines() => _store.getAll();

  @override
  Future<Machine?> getMachine(String machineId) =>
      _store.getOne(_validId(machineId));

  @override
  Future<void> seedMissingMachines() async {
    for (final machine in initialMachines(DateTime.now().toUtc())) {
      await _store.putIfAbsent(machine);
    }
  }
}

String _validId(String id) {
  if (id.trim().isEmpty || id.contains('/')) {
    throw const FormatException('Invalid machine ID');
  }
  return id;
}

final class FirestoreMachineDocumentStore implements MachineDocumentStore {
  FirestoreMachineDocumentStore(this._firestore);

  final FirebaseFirestore _firestore;
  CollectionReference<Map<String, dynamic>> get _machines =>
      _firestore.collection('machines');

  Machine _decode(DocumentSnapshot<Map<String, dynamic>> document) =>
      Machine.fromMap(
        document.id,
        document.data()!,
        decodeTimestamp: (value) {
          if (value is Timestamp) return value.toDate();
          throw const FormatException('Expected Firestore Timestamp');
        },
      );

  @override
  Stream<List<Machine>> watchAll() => _machines.snapshots().map(
    (snapshot) => [for (final document in snapshot.docs) _decode(document)],
  );

  @override
  Stream<Machine?> watchOne(String id) => _machines
      .doc(id)
      .snapshots()
      .map((document) => document.exists ? _decode(document) : null);

  @override
  Future<List<Machine>> getAll() async {
    final snapshot = await _machines.get(
      const GetOptions(source: Source.server),
    );
    return [for (final document in snapshot.docs) _decode(document)];
  }

  @override
  Future<Machine?> getOne(String id) async {
    final document = await _machines
        .doc(id)
        .get(const GetOptions(source: Source.server));
    return document.exists ? _decode(document) : null;
  }

  @override
  Future<void> putIfAbsent(Machine machine) async {
    final document = _machines.doc(machine.id);
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(document);
      if (existing.exists) return;
      transaction.set(document, {
        ...machine.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
