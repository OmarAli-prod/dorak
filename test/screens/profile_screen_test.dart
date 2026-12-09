import 'package:dorak/providers/member_provider.dart';
import 'package:dorak/screens/profile_screen.dart';
import 'package:dorak/services/member_identity_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

final class ProfileStore implements MemberIdentityStore {
  final values = <String, String>{};
  bool failReads = false;
  bool failNextNameWrite = false;
  int nameWrites = 0;

  @override
  Future<String?> getString(String key) async {
    if (failReads) {
      throw StateError('storage unavailable');
    }
    return values[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    if (key.contains('displayName')) {
      nameWrites++;
      if (failNextNameWrite) {
        failNextNameWrite = false;
        throw StateError('storage unavailable');
      }
    }
    values[key] = value;
  }
}

void main() {
  late ProfileStore store;
  late MemberProvider member;

  setUp(() async {
    store = ProfileStore();
    member = MemberProvider(
      MemberIdentityService(store, createMemberId: () => 'member-test'),
    );
    await member.load();
  });
  tearDown(() => member.dispose());

  Widget app() => ChangeNotifierProvider<MemberProvider>.value(
    value: member,
    child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
  );

  testWidgets('shows local ID and rejects blank and overlong names inline', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('TEST'), findsOneWidget); // member-test, stamped short
    expect(find.text('Workout history'), findsNothing);
    expect(find.text('Sign out'), findsNothing);

    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text('Save display name'));
    await tester.pump();
    expect(
      find.text('Enter a name with 1–40 characters after trimming.'),
      findsOneWidget,
    );
    expect(store.nameWrites, 0);

    await tester.enterText(find.byType(TextFormField), 'x' * 41);
    await tester.tap(find.text('Save display name'));
    await tester.pump();
    expect(
      find.text('Enter a name with 1–40 characters after trimming.'),
      findsOneWidget,
    );
    expect(store.nameWrites, 0);
  });

  testWidgets('trims and persists a valid name, then shows success', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '  Ada Lovelace  ');
    await tester.tap(find.text('Save display name'));
    await tester.pumpAndSettle();
    expect(find.text('Display name saved.'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsWidgets);
    expect(member.identity?.displayName, 'Ada Lovelace');
    expect(
      (await MemberIdentityService(store).load()).displayName,
      'Ada Lovelace',
    );
  });

  testWidgets('prefills previously saved name', (tester) async {
    await member.saveDisplayName('Mina');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller?.text,
      'Mina',
    );
    expect(find.text('Mina'), findsWidgets);
  });

  testWidgets('reflects a name saved elsewhere while the profile is mounted', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await member.saveDisplayName('Mina');
    await tester.pump();
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller?.text,
      'Mina',
    );
  });

  testWidgets('save failure keeps input and offers retry', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    store.failNextNameWrite = true;
    await tester.enterText(find.byType(TextFormField), 'Bob');
    await tester.tap(find.text('Save display name'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save your name. Try again.'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller?.text,
      'Bob',
    );
    expect(member.identity?.displayName, isNull);

    await tester.tap(find.text('Save display name'));
    await tester.pumpAndSettle();
    expect(find.text('Display name saved.'), findsOneWidget);
    expect(member.identity?.displayName, 'Bob');
    expect(store.nameWrites, 2);
  });

  testWidgets('profile load failure can be retried', (tester) async {
    member.dispose();
    store.failReads = true;
    member = MemberProvider(
      MemberIdentityService(store, createMemberId: () => 'member-test'),
    );
    await member.load();
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Could not load your profile.'), findsOneWidget);
    store.failReads = false;
    await tester.tap(find.text('Retry profile'));
    await tester.pumpAndSettle();
    expect(find.text('TEST'), findsOneWidget); // member-test, stamped short
  });
}
