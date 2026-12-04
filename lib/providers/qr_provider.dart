import 'package:flutter/foundation.dart';

import '../domain/machine_code.dart';
import '../repositories/machine_repository.dart';

/// Resolves camera and typed codes through the machine repository.
final class QrProvider extends ChangeNotifier {
  QrProvider(this._machines);

  final MachineRepository _machines;
  bool _disposed = false;
  bool pending = false;
  String? errorMessage;

  Future<String?> resolvePayload(String payload) =>
      _resolve(() => parseMachineQrPayload(payload));

  Future<String?> resolveCode(String rawCode) =>
      _resolve(() => validateMachineCode(rawCode.trim().toUpperCase()));

  Future<String?> _resolve(String Function() readCode) async {
    if (_disposed || pending) return null;
    pending = true;
    errorMessage = null;
    notifyListeners();
    try {
      final id = readCode();
      final machine = await _machines.getMachine(id);
      if (_disposed) return null;
      if (machine == null) {
        errorMessage = 'No machine with code $id.';
        return null;
      }
      return machine.id;
    } on FormatException {
      if (!_disposed) errorMessage = 'Invalid machine QR or code.';
      return null;
    } on Object {
      if (!_disposed) {
        errorMessage = 'Could not look up the machine. Try again.';
      }
      return null;
    } finally {
      if (!_disposed) {
        pending = false;
        notifyListeners();
      }
    }
  }

  void showScannerError(String message) {
    if (_disposed) return;
    errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
