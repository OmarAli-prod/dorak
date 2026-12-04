import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('configured Android client writes and reads remote Firestore', (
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
    final document = FirebaseFirestore.instance
        .collection('_core01_smoke')
        .doc();
    var created = false;
    try {
      await document.set({'result': 'ok'});
      created = true;
      final snapshot = await document.get(
        const GetOptions(source: Source.server),
      );
      expect(snapshot.exists, isTrue);
      expect(snapshot.data()?['result'], 'ok');
    } finally {
      try {
        if (created) await document.delete();
      } finally {
        await auth.signOut();
      }
    }

    await expectLater(
      document.get(const GetOptions(source: Source.server)),
      throwsA(
        isA<FirebaseException>().having(
          (error) => error.code,
          'code',
          'permission-denied',
        ),
      ),
    );
  });
}
