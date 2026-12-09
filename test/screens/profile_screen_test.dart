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

  // The name editor lives in a sheet opened from the plate card.
  Future<void> openEditor(WidgetTester tester) async {
    final set = find.text('Set your name');
    await tester.tap(set.evaluate().isNotEmpty ? set : find.text('Edit name'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows local ID and rejects blank and overlong names inline', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    // The ID sits small at the bottom of the screen.
    await tester.scrollUntilVisible(find.text('TEST'), 300); // member-test
    expect(find.text('Workout history'), findsNothing);
    expect(find.text('Sign out'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();

    await openEditor(tester);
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
    await openEditor(tester);
    await tester.enterText(find.byType(TextFormField), '  Ada Lovelace  ');
    await tester.tap(find.text('Save display name'));
    await tester.pumpAndSettle();
    expect(find.text('Display name saved.'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing); // sheet closed
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('AL'), findsOneWidget); // initials re-stamped
    expect(member.identity?.displayName, 'Ada Lovelace');
    expect(
      (await MemberIdentityService(store).load()).displayName,
      'Ada Lovelace',
    );
  });

  testWidgets('editor opens prefilled with the saved name', (tester) async {
    await member.saveDisplayName('Mina');
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openEditor(tester);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField)).controller?.text,
      'Mina',
    );
  });

  testWidgets('reflects a name saved elsewhere while the profile is mounted', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await member.saveDisplayName('Mina');
    await tester.pump();
    expect(find.text('Mina'), findsOneWidget);
    expect(find.text('Edit name'), findsOneWidget);
  });

  testWidgets('save failure keeps input and offers retry', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await openEditor(tester);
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
    await tester.scrollUntilVisible(find.text('TEST'), 300); // member-test
  });
}
