import 'dart:async';

import 'package:dorak/models/machine.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/services/member_identity_service.dart';

final class MemoryMachineRepository implements MachineRepository {
  final documents = <String, Machine>{};
  final all = StreamController<List<Machine>>.broadcast(sync: true);
  final one = <String, StreamController<Machine?>>{};

  StreamController<Machine?> controller(String id) => one.putIfAbsent(
    id,
    () => StreamController<Machine?>.broadcast(sync: true),
  );

  void emitAll() => all.add(documents.values.toList());
  void emitOne(String id) => controller(id).add(documents[id]);
  void emit(Machine machine) {
    documents[machine.id] = machine;
    emitAll();
    emitOne(machine.id);
  }

  @override
  Stream<List<Machine>> watchMachines() => all.stream;
  @override
  Stream<Machine?> watchMachine(String machineId) =>
      controller(machineId).stream;
  @override
  Future<List<Machine>> getMachines() async => documents.values.toList();
  @override
  Future<Machine?> getMachine(String machineId) async => documents[machineId];
  @override
  Future<void> seedMissingMachines() async {}

  Future<void> close() async {
    await all.close();
    for (final controller in one.values) {
      await controller.close();
    }
  }
}

final class MemoryQueueRepository implements QueueRepository {
  MemoryQueueRepository(this.machines);
  final MemoryMachineRepository machines;
  int calls = 0;
  Object? failure;
  Completer<void>? pending;

  @override
  Future<void> updateMachine(String machineId, MachineTransition change) async {
    calls++;
    if (pending != null) await pending!.future;
    if (failure != null) throw failure!;
    final current = machines.documents[machineId];
    if (current == null) {
      throw const QueueRepositoryException(
        QueueRepositoryFailure.machineNotFound,
      );
    }
    machines.emit(change(current));
  }
}

final class MemoryIdentityStore implements MemberIdentityStore {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}
