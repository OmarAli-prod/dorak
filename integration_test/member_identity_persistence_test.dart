import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('member identity persists in Android app storage', (
    tester,
  ) async {
    final preferences = SharedPreferencesAsync();
    const idKey = 'dorak.member.id.v1';
    const nameKey = 'dorak.member.displayName.v1';
    final previousId = await preferences.getString(idKey);
    final previousName = await preferences.getString(nameKey);
    try {
      final service = MemberIdentityService(
        SharedPreferencesMemberIdentityStore(preferences),
      );
      final memberId = await service.getOrCreateMemberId();
      await service.saveDisplayName('  Test Member  ');

      final reloaded = await MemberIdentityService(
        SharedPreferencesMemberIdentityStore(SharedPreferencesAsync()),
      ).load();
      expect(reloaded.memberId, memberId);
      expect(reloaded.displayName, 'Test Member');
      debugPrint('CORE03_MEMBER_ID=$memberId');
    } finally {
      if (previousId == null) {
        await preferences.remove(idKey);
      } else {
        await preferences.setString(idKey, previousId);
      }
      if (previousName == null) {
        await preferences.remove(nameKey);
      } else {
        await preferences.setString(nameKey, previousName);
      }
    }
  });
}
