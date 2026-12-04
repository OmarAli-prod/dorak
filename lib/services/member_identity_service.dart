import 'dart:math';

import 'package:characters/characters.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/member_identity.dart';

abstract interface class MemberIdentityStore {
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);
}

/// Device-backed store for the temporary member identity.
final class SharedPreferencesMemberIdentityStore
    implements MemberIdentityStore {
  SharedPreferencesMemberIdentityStore([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> getString(String key) => _preferences.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _preferences.setString(key, value);
}

/// Keeps a stable ID on this installation and a validated optional name.
final class MemberIdentityService {
  MemberIdentityService(this._store, {String Function()? createMemberId})
    : _createMemberId = createMemberId ?? generateMemberId;

  final MemberIdentityStore _store;
  final String Function() _createMemberId;
  Future<String>? _pendingId;

  static const _memberIdKey = 'dorak.member.id.v1';
  static const _displayNameKey = 'dorak.member.displayName.v1';

  Future<MemberIdentity> load() async {
    final memberId = await getOrCreateMemberId();
    final storedName = await _store.getString(_displayNameKey);
    return MemberIdentity(
      memberId: memberId,
      displayName: storedName == null ? null : validateDisplayName(storedName),
    );
  }

  /// Reuses one pending creation when multiple callers load at startup.
  Future<String> getOrCreateMemberId() => _pendingId ??= _loadOrCreateMemberId()
      .whenComplete(() => _pendingId = null);

  Future<String> _loadOrCreateMemberId() async {
    final storedId = await _store.getString(_memberIdKey);
    if (storedId != null && storedId.trim().isNotEmpty) return storedId;

    final memberId = _createMemberId();
    if (memberId.trim().isEmpty) {
      throw const FormatException('Generated member ID must not be empty');
    }
    await _store.setString(_memberIdKey, memberId);
    return memberId;
  }

  Future<void> saveDisplayName(String rawName) async {
    await _store.setString(_displayNameKey, validateDisplayName(rawName));
  }

  static String validateDisplayName(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty || name.characters.length > 40) {
      throw const FormatException('Display name must contain 1–40 characters');
    }
    return name;
  }
}

/// 128 random bits make IDs independent across separate installations.
String generateMemberId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return 'member-$hex';
}
