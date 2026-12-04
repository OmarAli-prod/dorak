import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/main.dart';
import 'package:dorak/models/machine.dart';
import 'package:dorak/providers/app_providers.dart';
import 'package:dorak/providers/machine_list_provider.dart';
import 'package:dorak/providers/read_status.dart';
import 'package:dorak/screens/dashboard_screen.dart';
import 'package:dorak/screens/machine_detail_screen.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'signed-in UI reads live machines and Join/Done updates the detail',
    (tester) async {
      const email = String.fromEnvironment('CORE01_TEST_EMAIL');
      const password = String.fromEnvironment('CORE01_TEST_PASSWORD');
      if (email.isEmpty || password.isEmpty) {
        throw StateError(
          'CORE01_TEST_EMAIL and CORE01_TEST_PASSWORD are required',
        );
      }
      await FirebaseBootstrap.initialize();
      final auth = FirebaseAuth.instance;
      await auth.signInWithEmailAndPassword(email: email, password: password);
      final firestore = FirebaseFirestore.instance;
      final id = 'UI0102-${DateTime.now().microsecondsSinceEpoch}';
      final document = firestore.collection('machines').doc(id);
      final fixture = Machine(
        id: id,
        name: 'Live UI test machine',
        muscleGroup: 'Test',
        turnDurationSeconds: 300,
        occupant: null,
        waiting: const [],
        updatedAt: DateTime.now().toUtc(),
      );
      try {
        await document.set(fixture.toMap());
        await tester.pumpWidget(const AppProviders(child: DorakApp()));
        final list = tester
            .element(find.byType(DashboardScreen))
            .read<MachineListProvider>();
        await tester.runAsync(() async {
          for (var attempt = 0; attempt < 100; attempt++) {
            if (list.status == ReadStatus.ready &&
                list.machines.any((machine) => machine.id == id)) {
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          throw StateError(
            'Live dashboard stream did not show the test machine',
          );
        });
        await tester.pump();
        expect(list.machines.any((machine) => machine.id == id), isTrue);
        await tester.pumpWidget(
          AppProviders(
            child: MaterialApp(home: MachineDetailScreen(machineId: id)),
          ),
        );
        await tester.runAsync(() async {
          for (var attempt = 0; attempt < 100; attempt++) {
            if (find.text('Live UI test machine').evaluate().isNotEmpty &&
                (find.text('Start now').evaluate().isNotEmpty ||
                    find.text('Set name to join').evaluate().isNotEmpty)) {
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 100));
            await tester.pump();
          }
          throw StateError('Live detail stream did not show the test machine');
        });
        await tester.pump();
        if (find.text('Set name to join').evaluate().isNotEmpty) {
          await tester.tap(find.text('Set name to join'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField).last, 'UI Test Member');
          await tester.tap(find.text('Save and join'));
        } else {
          await tester.tap(find.text('Start now'));
        }
        await tester.runAsync(() async {
          for (var attempt = 0; attempt < 100; attempt++) {
            final snapshot = await document.get(
              const GetOptions(source: Source.server),
            );
            if (snapshot.data()?['occupant'] != null) return;
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          throw StateError('Join did not persist');
        });
        await tester.pump();
        expect(find.text("I'm done"), findsOneWidget);
        await tester.tap(find.text("I'm done"));
        await tester.runAsync(() async {
          for (var attempt = 0; attempt < 100; attempt++) {
            final snapshot = await document.get(
              const GetOptions(source: Source.server),
            );
            if (snapshot.data()?['occupant'] == null) return;
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          throw StateError('Done did not persist');
        });
        await tester.pump();
        expect(find.text('Start now'), findsOneWidget);
      } finally {
        await auth.signOut();
      }
    },
  );
}
