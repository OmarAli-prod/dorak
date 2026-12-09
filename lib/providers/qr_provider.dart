import 'package:flutter/foundation.dart';

import '../domain/machine_code.dart';
import '../repositories/machine_repository.dart';

/// Why the last lookup failed; the scan screen titles its error card from it.
enum QrError { notDorak, invalidCode, notFound, network, camera }

/// Resolves camera and typed codes through the machine repository.
final class QrProvider extends ChangeNotifier {
  QrProvider(this._machines);

  final MachineRepository _machines;
  bool _disposed = false;
  bool pending = false;
  String? errorMessage;
  QrError? error;

  Future<String?> resolvePayload(String payload) => _resolve(
    () => parseMachineQrPayload(payload),
    QrError.notDorak,
    "This QR code isn't a Dorak machine sticker. Look for the Dorak sticker "
    'with a machine code printed under it.',
  );

  Future<String?> resolveCode(String rawCode) => _resolve(
    () => validateMachineCode(rawCode.trim().toUpperCase()),
    QrError.invalidCode,
    "Machine codes can't contain spaces or slashes. Copy it exactly as printed.",
  );

  Future<String?> _resolve(
    String Function() readCode,
    QrError invalid,
    String invalidMessage,
  ) async {
    if (_disposed || pending) return null;
    pending = true;
    errorMessage = null;
    error = null;
    notifyListeners();
    try {
      final id = readCode();
      final machine = await _machines.getMachine(id);
      if (_disposed) return null;
      if (machine == null) {
        _fail(QrError.notFound, 'No machine with code $id at this gym.');
        return null;
      }
      return machine.id;
    } on FormatException {
      _fail(invalid, invalidMessage);
      return null;
    } on Object {
      _fail(
        QrError.network,
        "Couldn't reach Dorak. Check your connection and try again.",
      );
      return null;
    } finally {
      if (!_disposed) {
        pending = false;
        notifyListeners();
      }
    }
  }

  void _fail(QrError kind, String message) {
    if (_disposed) return;
    error = kind;
    errorMessage = message;
  }

  void showScannerError(String message) {
    if (_disposed) return;
    error = QrError.camera;
    errorMessage = message;
    notifyListeners();
  }

  void clearError() {
    if (_disposed || error == null) return;
    error = null;
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
