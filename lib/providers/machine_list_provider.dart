import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/machine.dart';
import '../repositories/machine_repository.dart';
import 'read_status.dart';

final class MachineListProvider extends ChangeNotifier {
  MachineListProvider(this._repository) {
    retry();
  }

  final MachineRepository _repository;
  StreamSubscription<List<Machine>>? _subscription;
  int _generation = 0;
  bool _disposed = false;

  ReadStatus status = ReadStatus.loading;
  List<Machine> machines = const [];
  Object? error;

  void retry() {
    if (_disposed) return;
    final generation = ++_generation;
    _subscription?.cancel();
    status = ReadStatus.loading;
    machines = const [];
    error = null;
    _notify();
    try {
      _subscription = _repository.watchMachines().listen(
        (value) {
          if (_disposed || generation != _generation) return;
          machines = List.unmodifiable(value);
          status = machines.isEmpty ? ReadStatus.empty : ReadStatus.ready;
          error = null;
          _notify();
        },
        onError: (Object failure) {
          if (_disposed || generation != _generation) return;
          machines = const [];
          status = ReadStatus.error;
          error = failure;
          _notify();
        },
      );
    } on Object catch (failure) {
      status = ReadStatus.error;
      error = failure;
      _notify();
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
