import 'package:flutter/foundation.dart';

import '../models/member_identity.dart';
import '../services/member_identity_service.dart';

enum MemberStatus { loading, ready, error }

final class MemberProvider extends ChangeNotifier {
  MemberProvider(this._service) {
    load();
  }

  final MemberIdentityService _service;
  bool _disposed = false;
  MemberStatus status = MemberStatus.loading;
  MemberIdentity? identity;
  Object? error;

  Future<void> load() async {
    if (_disposed) return;
    status = MemberStatus.loading;
    error = null;
    notifyListeners();
    try {
      final value = await _service.load();
      if (_disposed) return;
      identity = value;
      status = MemberStatus.ready;
      notifyListeners();
    } on Object catch (failure) {
      if (_disposed) return;
      status = MemberStatus.error;
      error = failure;
      notifyListeners();
    }
  }

  Future<void> saveDisplayName(String name) async {
    await _service.saveDisplayName(name);
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
