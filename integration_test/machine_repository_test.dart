import 'package:dorak/models/machine.dart';
import 'package:dorak/repositories/firestore_machine_repository.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('seeds and reads remote machine documents and streams updates', (
    tester,
  ) async {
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
    try {
      final repository = FirestoreMachineRepository();
      await repository.seedMissingMachines();
      final machines = await repository.getMachines();
      expect(machines.length, greaterThanOrEqualTo(5));
      final first = await repository.getMachine('DRK-01');
      expect(first?.id, 'DRK-01');
      expect(await repository.getMachine('DATA-01-MISSING'), isNull);
      expect(
        await repository.watchMachines().first,
        contains(
          isA<Machine>().having((machine) => machine.id, 'id', 'DRK-01'),
        ),
      );
      expect((await repository.watchMachine('DRK-01').first)?.id, 'DRK-01');
      expect(await repository.watchMachine('DATA-01-MISSING').first, isNull);
      await repository.seedMissingMachines();
      expect(
        (await repository.getMachine('DRK-01'))?.updatedAt,
        first?.updatedAt,
      );
    } finally {
      await auth.signOut();
    }
  });
}
