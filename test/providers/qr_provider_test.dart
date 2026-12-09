import 'dart:async';

import 'package:dorak/models/machine.dart';
import 'package:dorak/providers/qr_provider.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class LookupRepository implements MachineRepository {
  Machine? machine;
  Object? error;
  Completer<void>? hold;
  int calls = 0;

  @override
  Future<Machine?> getMachine(String id) async {
    calls++;
    if (hold != null) await hold!.future;
    if (error != null) throw error!;
    return machine?.id == id ? machine : null;
  }

  @override
  Future<List<Machine>> getMachines() async => [];
  @override
  Stream<List<Machine>> watchMachines() => const Stream.empty();
  @override
  Stream<Machine?> watchMachine(String machineId) => const Stream.empty();
  @override
  Future<void> seedMissingMachines() async {}
}

void main() {
  late LookupRepository repo;
  late QrProvider qr;
  setUp(() {
    repo = LookupRepository()
      ..machine = Machine(
        id: 'DRK-01',
        name: 'Bench Press',
        muscleGroup: 'Chest',
        turnDurationSeconds: 300,
        occupant: null,
        waiting: const [],
        updatedAt: DateTime.utc(2026),
      );
    qr = QrProvider(repo);
  });
  tearDown(() => qr.dispose());

  test('valid QR and typed code resolve to repository machine', () async {
    expect(await qr.resolvePayload('dorak:machine:DRK-01'), 'DRK-01');
    expect(await qr.resolveCode(' drk-01 '), 'DRK-01');
    expect(repo.calls, 2);
    expect(qr.errorMessage, isNull);
  });

  test('malformed QR never queries repository', () async {
    expect(await qr.resolvePayload('DRK-01'), isNull);
    expect(qr.error, QrError.notDorak);
    expect(qr.errorMessage, contains("isn't a Dorak machine sticker"));
    expect(repo.calls, 0);
  });

  test('unknown machine and backend failure show distinct feedback', () async {
    expect(await qr.resolvePayload('dorak:machine:MISSING'), isNull);
    expect(qr.error, QrError.notFound);
    expect(qr.errorMessage, contains('No machine'));
    repo.error = StateError('permission denied');
    expect(await qr.resolvePayload('dorak:machine:DRK-01'), isNull);
    expect(qr.error, QrError.network);
    expect(qr.errorMessage, contains("Couldn't reach Dorak"));
  });

  test('concurrent callbacks make one lookup', () async {
    repo.hold = Completer<void>();
    final first = qr.resolvePayload('dorak:machine:DRK-01');
    expect(qr.pending, isTrue);
    expect(await qr.resolvePayload('dorak:machine:DRK-01'), isNull);
    expect(repo.calls, 1);
    repo.hold!.complete();
    expect(await first, 'DRK-01');
    expect(qr.pending, isFalse);
  });
}
