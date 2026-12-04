import 'package:dorak/services/firebase_bootstrap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('creates options from a complete Android app configuration', () {
    final options = FirebaseBootstrap.options(
      apiKey: ' key ',
      appId: ' app-id ',
      messagingSenderId: ' sender ',
      projectId: ' dorak-dev ',
    );
    expect(options.apiKey, 'key');
    expect(options.appId, 'app-id');
    expect(options.messagingSenderId, 'sender');
    expect(options.projectId, 'dorak-dev');
  });

  test('rejects each missing Firebase configuration value', () {
    final complete = ['key', 'app-id', 'sender', 'dorak-dev'];
    for (var i = 0; i < complete.length; i++) {
      final values = [...complete]..[i] = '  ';
      expect(
        () => FirebaseBootstrap.options(
          apiKey: values[0],
          appId: values[1],
          messagingSenderId: values[2],
          projectId: values[3],
        ),
        throwsFormatException,
      );
    }
  });
}
