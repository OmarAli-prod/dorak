/// Text encoded on a machine's physical QR sticker.
const machineQrPrefix = 'dorak:machine:';

String parseMachineQrPayload(String payload) {
  if (!payload.startsWith(machineQrPrefix)) {
    throw const FormatException('Invalid machine QR code');
  }
  return validateMachineCode(payload.substring(machineQrPrefix.length));
}

String validateMachineCode(String code) {
  final id = code.trim();
  if (id.isEmpty ||
      id != code ||
      id.contains('/') ||
      RegExp(r'\s').hasMatch(id)) {
    throw const FormatException('Invalid machine code');
  }
  return id;
}
