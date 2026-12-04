import 'package:dorak/firebase_options.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Android Firebase options identify the registered Dorak app', () {
    final options = DefaultFirebaseOptions.android;
    expect(options.apiKey, isNotEmpty);
    expect(options.appId, '1:526087698522:android:2e625589d203c4bc0b0063');
    expect(options.messagingSenderId, '526087698522');
    expect(options.projectId, 'dorak-7290d');
    expect(options.storageBucket, 'dorak-7290d.firebasestorage.app');
  });
}
