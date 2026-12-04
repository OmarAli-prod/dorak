import 'dart:async';

import 'package:dorak/models/machine.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart';
import 'package:flutter_test/flutter_test.dart';

final class MemoryMachineStore implements MachineDocumentStore {
  final documents = <String, Machine>{};
  final all = StreamController<List<Machine>>.broadcast();
  final one = StreamController<Machine?>.broadcast();
  Object? failure;
  int writes = 0;

  @override
  Future<List<Machine>> getAll() async {
    if (failure != null) throw failure!;
    return documents.values.toList();
  }

  @override
  Future<Machine?> getOne(String id) async {
    if (failure != null) throw failure!;
    return documents[id];
  }

  @override
  Future<void> putIfAbsent(Machine machine) async {
    if (failure != null) throw failure!;
    if (!documents.containsKey(machine.id)) {
      documents[machine.id] = machine;
      writes++;
    }
  }

  @override
  Stream<List<Machine>> watchAll() => all.stream;

  @override
  Stream<Machine?> watchOne(String id) => one.stream;

  Future<void> close() async {
    await all.close();
    await one.close();
  }
}

void main() {
  late MemoryMachineStore store;
  late FirestoreMachineRepository repository;

  setUp(() {
    store = MemoryMachineStore();
    repository = FirestoreMachineRepository.withStore(store);
  });
  tearDown(() => store.close());

  test(
    'seeds ten valid machines, preserving existing state on repeat',
    () async {
      await repository.seedMissingMachines();
      expect(store.documents, hasLength(10));
      expect(store.documents.keys, containsAll(['DRK-01', 'DRK-05', 'DRK-10']));
      expect(
        store.documents.values.every((m) => m.status == MachineStatus.free),
        isTrue,
      );
      expect(store.writes, 10);

      final existing = store.documents['DRK-01']!;
      await repository.seedMissingMachines();
      expect(store.documents['DRK-01'], same(existing));
      expect(store.writes, 10);
    },
  );

  test('read APIs distinguish empty and missing from errors', () async {
    expect(await repository.getMachines(), isEmpty);
    expect(await repository.getMachine('unknown'), isNull);
    expect(() => repository.getMachine(''), throwsFormatException);
    expect(() => repository.watchMachine('a/b'), throwsFormatException);
    store.failure = StateError('offline');
    await expectLater(repository.getMachines(), throwsStateError);
    await expectLater(repository.getMachine('DRK-01'), throwsStateError);
    await expectLater(repository.seedMissingMachines(), throwsStateError);
  });

  test('streams deliver live, empty, missing and error events', () async {
    final allEvents = <List<Machine>>[];
    final oneEvents = <Machine?>[];
    final errors = <Object>[];
    final allSubscription = repository.watchMachines().listen(
      allEvents.add,
      onError: (Object error) => errors.add(error),
    );
    final oneSubscription = repository
        .watchMachine('DRK-01')
        .listen(oneEvents.add, onError: (Object error) => errors.add(error));
    await repository.seedMissingMachines();
    store.all.add([]);
    store.one.add(null);
    store.all.add(store.documents.values.toList());
    store.one.add(store.documents['DRK-01']);
    store.all.addError(StateError('denied'));
    store.one.addError(StateError('denied'));
    await Future<void>.delayed(Duration.zero);
    expect(allEvents.map((event) => event.length), [0, 10]);
    expect(oneEvents, [null, store.documents['DRK-01']]);
    expect(errors, hasLength(2));
    await allSubscription.cancel();
    await oneSubscription.cancel();
  });
}
