import 'dart:async';

import 'package:dorak/models/machine.dart';
import 'package:dorak/models/member_identity.dart';
import 'package:dorak/repositories/machine_repository.dart';
import 'package:dorak/repositories/queue_repository.dart';
import 'package:dorak/providers/machine_detail_provider.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/read_status.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeMachineRepository implements MachineRepository {
  FakeMachineRepository() {
    all = StreamController<List<Machine>>.broadcast(
      sync: true,
      onListen: () => allListeners++,
      onCancel: () => allListeners--,
    );
  }

  late final StreamController<List<Machine>> all;
  final one = <String, StreamController<Machine?>>{};
  final oneListeners = <String, int>{};
  int allListeners = 0;

  StreamController<Machine?> controller(String id) => one.putIfAbsent(
    id,
    () => StreamController<Machine?>.broadcast(
      sync: true,
      onListen: () => oneListeners[id] = (oneListeners[id] ?? 0) + 1,
      onCancel: () => oneListeners[id] = (oneListeners[id] ?? 0) - 1,
    ),
  );

  @override
  Stream<List<Machine>> watchMachines() => all.stream;
  @override
  Stream<Machine?> watchMachine(String machineId) =>
      controller(machineId).stream;
  @override
  Future<List<Machine>> getMachines() async => [];
  @override
  Future<Machine?> getMachine(String machineId) async => null;
  @override
  Future<void> seedMissingMachines() async {}

  Future<void> close() async {
    await all.close();
    for (final controller in one.values) {
      await controller.close();
    }
  }
}

final class FakeQueueRepository implements QueueRepository {
  int calls = 0;
  Object? failure;
  Completer<void>? pending;

  @override
  Future<void> updateMachine(String machineId, MachineTransition change) async {
    calls++;
    if (pending != null) await pending!.future;
    if (failure != null) throw failure!;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 5);
  Machine machine(String id) => Machine(
    id: id,
    name: 'Bench Press',
    muscleGroup: 'Chest',
    turnDurationSeconds: 300,
    occupant: null,
    waiting: const [],
    updatedAt: now,
  );

  late FakeMachineRepository machines;
  late FakeQueueRepository queues;
  setUp(() {
    machines = FakeMachineRepository();
    queues = FakeQueueRepository();
  });
  tearDown(() => machines.close());

  test(
    'list provider reports loading, empty, ready, error, retry and disposal',
    () {
      final provider = MachineListProvider(machines);
      var changes = 0;
      provider.addListener(() => changes++);
      expect(provider.status, ReadStatus.loading);
      expect(machines.allListeners, 1);
      machines.all.add([]);
      expect(provider.status, ReadStatus.empty);
      machines.all.add([machine('DRK-01')]);
      expect(provider.status, ReadStatus.ready);
      expect(provider.machines.single.id, 'DRK-01');
      expect(() => provider.machines.clear(), throwsUnsupportedError);
      machines.all.addError(StateError('offline'));
      expect(provider.status, ReadStatus.error);
      expect(provider.error, isA<StateError>());
      provider.retry();
      expect(provider.status, ReadStatus.loading);
      expect(provider.error, isNull);
      expect(machines.allListeners, 1);
      provider.dispose();
      expect(machines.allListeners, 0);
      final before = changes;
      machines.all.add([machine('DRK-02')]);
      expect(changes, before);
    },
  );

  test(
    'detail provider switches subscriptions and ignores old machine events',
    () {
      final provider = MachineDetailProvider(machines, queues, 'DRK-01');
      expect(provider.status, ReadStatus.loading);
      expect(machines.oneListeners['DRK-01'], 1);
      machines.controller('DRK-01').add(null);
      expect(provider.status, ReadStatus.empty);
      machines.controller('DRK-01').add(machine('DRK-01'));
      expect(provider.status, ReadStatus.ready);
      provider.setMachineId('DRK-02');
      expect(provider.status, ReadStatus.loading);
      expect(provider.machine, isNull);
      expect(machines.oneListeners['DRK-01'], 0);
      expect(machines.oneListeners['DRK-02'], 1);
      machines.controller('DRK-01').add(machine('DRK-01'));
      expect(provider.machine, isNull);
      machines.controller('DRK-02').add(machine('DRK-02'));
      expect(provider.machine?.id, 'DRK-02');
      machines.controller('DRK-02').addError(StateError('denied'));
      expect(provider.status, ReadStatus.error);
      expect(provider.readError, isA<StateError>());
      provider.dispose();
      expect(machines.oneListeners['DRK-02'], 0);
    },
  );

  test(
    'detail commands guard pending taps and wait for stream to change state',
    () async {
      final provider = MachineDetailProvider(machines, queues, 'DRK-01');
      machines.controller('DRK-01').add(machine('DRK-01'));
      queues.pending = Completer<void>();
      const member = MemberIdentity(memberId: 'a', displayName: 'Alice');
      final first = provider.join(member);
      expect(provider.commandStatus, CommandStatus.pending);
      expect(await provider.join(member), isFalse);
      expect(queues.calls, 1);
      queues.pending!.complete();
      expect(await first, isTrue);
      expect(provider.commandStatus, CommandStatus.succeeded);
      expect(provider.commandMessage, 'Joined machine.');
      expect(provider.machine?.occupant, isNull);
      expect(await provider.leave('a', 'entry-a'), isTrue);
      expect(provider.commandMessage, 'Left queue.');
      expect(await provider.done('a', 'turn-a'), isTrue);
      expect(provider.commandMessage, 'Turn completed.');
      expect(queues.calls, 3);
      provider.dispose();
    },
  );

  test('detail command failure and read unavailable expose feedback', () async {
    final provider = MachineDetailProvider(machines, queues, 'DRK-01');
    expect(await provider.done('a', 'turn-a'), isFalse);
    expect(provider.commandFailure, QueueRepositoryFailure.machineNotFound);
    machines.controller('DRK-01').add(machine('DRK-01'));
    queues.failure = const QueueRepositoryException(
      QueueRepositoryFailure.staleTurn,
    );
    expect(await provider.done('a', 'old-turn'), isFalse);
    expect(provider.commandStatus, CommandStatus.failed);
    expect(provider.commandFailure, QueueRepositoryFailure.staleTurn);
    expect(provider.commandMessage, contains('turn'));
    queues.failure = StateError('network');
    expect(await provider.done('a', 'turn-a'), isFalse);
    expect(provider.commandFailure, QueueRepositoryFailure.unavailable);
    provider.dispose();
  });

  test(
    'old command completion does not overwrite new machine feedback',
    () async {
      final provider = MachineDetailProvider(machines, queues, 'DRK-01');
      machines.controller('DRK-01').add(machine('DRK-01'));
      queues.pending = Completer<void>();
      final old = provider.done('a', 'turn-a');
      provider.setMachineId('DRK-02');
      machines.controller('DRK-02').add(machine('DRK-02'));
      queues.pending!.complete();
      expect(await old, isTrue);
      expect(provider.machine?.id, 'DRK-02');
      expect(provider.commandStatus, CommandStatus.idle);
      provider.dispose();
    },
  );
}
