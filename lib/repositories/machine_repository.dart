import '../models/machine.dart';

/// Data access contract; an empty list means the collection has no machines.
/// A missing single document is returned as null. Read failures are stream or
/// Future errors, so consumers can distinguish them from empty results.
abstract interface class MachineRepository {
  Stream<List<Machine>> watchMachines();
  Stream<Machine?> watchMachine(String machineId);
  Future<List<Machine>> getMachines();
  Future<Machine?> getMachine(String machineId);
  Future<void> seedMissingMachines();
}
