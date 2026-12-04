import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter_test/flutter_test.dart';

final class MemoryIdentityStore implements MemberIdentityStore {
  final values = <String, String>{};
  bool failNextWrite = false;

  @override
  Future<String?> getString(String key) async {
    await Future<void>.delayed(Duration.zero);
    return values[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    if (failNextWrite) {
      failNextWrite = false;
      throw StateError('storage unavailable');
    }
    values[key] = value;
  }
}

void main() {
  test(
    'generated ID survives service recreation using the same store',
    () async {
      final store = MemoryIdentityStore();
      final first = await MemberIdentityService(store).load();
      final afterRestart = await MemberIdentityService(store).load();

      expect(first.memberId, matches(RegExp(r'^member-[0-9a-f]{32}$')));
      expect(first.displayName, isNull);
      expect(afterRestart.memberId, first.memberId);
      expect(store.values.length, 1);
    },
  );

  test('separate installation stores receive distinct generated IDs', () async {
    final first = await MemberIdentityService(MemoryIdentityStore()).load();
    final second = await MemberIdentityService(MemoryIdentityStore()).load();

    expect(first.memberId, isNot(second.memberId));
  });

  test('concurrent loads generate and save only one ID', () async {
    final store = MemoryIdentityStore();
    var generations = 0;
    final service = MemberIdentityService(
      store,
      createMemberId: () => 'member-${++generations}',
    );

    final ids = await Future.wait([
      service.getOrCreateMemberId(),
      service.getOrCreateMemberId(),
      service.getOrCreateMemberId(),
    ]);
    expect(ids, everyElement('member-1'));
    expect(generations, 1);
    expect((await MemberIdentityService(store).load()).memberId, 'member-1');
  });

  test('name is trimmed, validated and restored with identity', () async {
    final store = MemoryIdentityStore();
    final service = MemberIdentityService(store);
    final fortyEmoji = List.filled(40, '👍🏽').join();
    await service.saveDisplayName('  Ada  ');
    final identity = await MemberIdentityService(store).load();
    expect(identity.displayName, 'Ada');

    await service.saveDisplayName(fortyEmoji);
    expect((await service.load()).displayName, fortyEmoji);
    for (final invalid in [
      '',
      '   ',
      'x'.padRight(41, 'x'),
      List.filled(41, '👍🏽').join(),
    ]) {
      await expectLater(
        service.saveDisplayName(invalid),
        throwsFormatException,
      );
    }
    expect((await service.load()).displayName, fortyEmoji);
  });

  test('storage failure is reported and can be retried', () async {
    final store = MemoryIdentityStore()..failNextWrite = true;
    final service = MemberIdentityService(store);
    await expectLater(service.getOrCreateMemberId(), throwsStateError);
    expect(store.values, isEmpty);

    final memberId = await service.getOrCreateMemberId();
    expect(memberId, matches(RegExp(r'^member-[0-9a-f]{32}$')));
    await service.saveDisplayName('Ada');
    store.failNextWrite = true;
    await expectLater(service.saveDisplayName('Bob'), throwsStateError);
    expect((await service.load()).displayName, 'Ada');
  });
}
