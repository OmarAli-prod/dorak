import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('configured Android client writes and reads remote Firestore', (
    tester,
  ) async {
    await FirebaseBootstrap.initialize();
    final document = FirebaseFirestore.instance
        .collection('_core01_smoke')
        .doc();
    try {
      await document.set({'result': 'ok'});
      final snapshot = await document.get(
        const GetOptions(source: Source.server),
      );
      expect(snapshot.exists, isTrue);
      expect(snapshot.data()?['result'], 'ok');
    } finally {
      await document.delete();
    }
  });
}
