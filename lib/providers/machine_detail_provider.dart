import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/claim_turn.dart';
import '../domain/done_queue.dart';
import '../domain/join_queue.dart';
import '../domain/leave_queue.dart';
import '../models/machine.dart';
import '../models/member_identity.dart';
import '../repositories/machine_repository.dart';
import '../repositories/queue_repository.dart';
import 'read_status.dart';

enum CommandStatus { idle, pending, succeeded, failed }

/// Owns one machine subscription and coordinates transactional commands.
final class MachineDetailProvider extends ChangeNotifier {
  MachineDetailProvider(
    this._machines,
    QueueRepository queues,
    String machineId,
  ) : _join = JoinQueue(queues),
      _leave = LeaveQueue(queues),
      _done = DoneQueue(queues),
      _claim = ClaimTurn(queues),
      _machineId = machineId {
    retry();
  }

  final MachineRepository _machines;
  final JoinQueue _join;
  final LeaveQueue _leave;
  final DoneQueue _done;
  final ClaimTurn _claim;
  StreamSubscription<Machine?>? _subscription;
  int _generation = 0;
  bool _disposed = false;
  String _machineId;

  String get machineId => _machineId;
  ReadStatus status = ReadStatus.loading;
  Machine? machine;
  Object? readError;
  CommandStatus commandStatus = CommandStatus.idle;
  QueueRepositoryFailure? commandFailure;
  String? commandMessage;

  void setMachineId(String machineId) {
    if (_disposed) return;
    if (_machineId == machineId) return;
    _machineId = machineId;
    retry();
  }

  void retry() {
    if (_disposed) return;
    final generation = ++_generation;
    _subscription?.cancel();
    status = ReadStatus.loading;
    machine = null;
    readError = null;
    commandStatus = CommandStatus.idle;
    commandFailure = null;
    commandMessage = null;
    _notify();
    try {
      _subscription = _machines
          .watchMachine(_machineId)
          .listen(
            (value) {
              if (_disposed || generation != _generation) return;
              machine = value;
              status = value == null ? ReadStatus.empty : ReadStatus.ready;
              readError = null;
              _notify();
            },
            onError: (Object failure) {
              if (_disposed || generation != _generation) return;
              machine = null;
              status = ReadStatus.error;
              readError = failure;
              _notify();
            },
          );
    } on Object catch (failure) {
      status = ReadStatus.error;
      readError = failure;
      _notify();
    }
  }

  Future<bool> join(MemberIdentity member) =>
      _run((id) => _join.join(id, member), 'Joined machine.');

  Future<bool> leave(String memberId, String entryId) =>
      _run((id) => _leave.leave(id, memberId, entryId), 'Left queue.');

  Future<bool> done(String memberId, String turnId) =>
      _run((id) => _done.done(id, memberId, turnId), 'Turn completed.');

  Future<bool> claim(String memberId, String turnId) =>
      _run((id) => _claim.claim(id, memberId, turnId), 'Turn claimed.');

  Future<bool> skip(String memberId, String entryId, String turnId) =>
      _run((id) => _claim.skip(id, memberId, entryId, turnId), 'Turn taken.');

  Future<bool> setOutOfOrder(bool value) => _run(
    (id) => _claim.setOutOfOrder(id, value),
    value ? 'Reported out of order.' : 'Marked as working.',
  );

  Future<bool> _run(
    Future<void> Function(String machineId) command,
    String successMessage,
  ) async {
    if (_disposed || commandStatus == CommandStatus.pending) return false;
    if (status != ReadStatus.ready) {
      commandStatus = CommandStatus.failed;
      commandFailure = QueueRepositoryFailure.machineNotFound;
      commandMessage = 'Machine is not available.';
      _notify();
      return false;
    }
    final generation = _generation;
    final id = _machineId;
    commandStatus = CommandStatus.pending;
    commandFailure = null;
    commandMessage = null;
    _notify();
    try {
      await command(id);
      if (_disposed || generation != _generation) return true;
      commandStatus = CommandStatus.succeeded;
      commandMessage = successMessage;
      _notify();
      return true;
    } on QueueRepositoryException catch (failure) {
      if (!_disposed && generation == _generation) {
        commandStatus = CommandStatus.failed;
        commandFailure = failure.failure;
        commandMessage = switch (failure.failure) {
          QueueRepositoryFailure.invalidInput =>
            'Check your input and try again.',
          QueueRepositoryFailure.machineNotFound => 'Machine was not found.',
          QueueRepositoryFailure.alreadyJoined =>
            'You already joined this machine.',
          QueueRepositoryFailure.notWaiting =>
            'You are not waiting for this machine.',
          QueueRepositoryFailure.staleEntry => 'Your queue entry has changed.',
          QueueRepositoryFailure.notOccupant =>
            'You are not using this machine.',
          QueueRepositoryFailure.staleTurn => 'This turn has already changed.',
          QueueRepositoryFailure.unavailable =>
            'Service is unavailable. Try again.',
          QueueRepositoryFailure.outOfOrder =>
            'This machine is out of order. Nobody can join right now.',
          QueueRepositoryFailure.tooEarly =>
            'They still have time to claim their turn.',
          QueueRepositoryFailure.notNext =>
            'Only the next person in line can take this turn.',
        };
        _notify();
      }
      return false;
    } on Object {
      if (!_disposed && generation == _generation) {
        commandStatus = CommandStatus.failed;
        commandFailure = QueueRepositoryFailure.unavailable;
        commandMessage = 'Service is unavailable. Try again.';
        _notify();
      }
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _subscription?.cancel();
    super.dispose();
  }
}
