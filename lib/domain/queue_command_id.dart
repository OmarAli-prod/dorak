import 'dart:math';

/// Random 128-bit command ID, generated before retried transactions.
String generateQueueCommandId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
}
