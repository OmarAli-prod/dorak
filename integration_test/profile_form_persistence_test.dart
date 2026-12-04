import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/screens/profile_screen.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('profile form persists a trimmed name in Android app storage', (
    tester,
  ) async {
    const idKey = 'dorak.member.id.v1';
    const nameKey = 'dorak.member.displayName.v1';
    final preferences = SharedPreferencesAsync();
    final previousId = await preferences.getString(idKey);
    final previousName = await preferences.getString(nameKey);

    try {
      final member = MemberProvider(
        MemberIdentityService(
          SharedPreferencesMemberIdentityStore(preferences),
        ),
      );
      await member.load();
      await tester.pumpWidget(
        ChangeNotifierProvider<MemberProvider>.value(
          value: member,
          child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
        ),
      );
      await tester.enterText(find.byType(TextFormField), '  UI-03 Member  ');
      await tester.tap(find.text('Save display name'));
      await tester.pumpAndSettle();
      expect(find.text('Display name saved.'), findsOneWidget);
      expect(member.identity?.displayName, 'UI-03 Member');

      await tester.pumpWidget(const SizedBox.shrink());
      member.dispose();
      final restored = await MemberIdentityService(
        SharedPreferencesMemberIdentityStore(SharedPreferencesAsync()),
      ).load();
      expect(restored.displayName, 'UI-03 Member');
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
