import 'package:dorak/domain/machine_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('machine QR payload uses the exact prefix and nonempty document ID', () {
    expect(parseMachineQrPayload('dorak:machine:DRK-01'), 'DRK-01');
    for (final payload in [
      '',
      'DRK-01',
      'Dorak:machine:DRK-01',
      'dorak:machine:',
      'dorak:machine: ',
      'dorak:machine:DRK-01 ',
      'dorak:machine:DRK/01',
      'dorak:machine:DRK\n01',
    ]) {
      expect(() => parseMachineQrPayload(payload), throwsFormatException);
    }
  });
}
