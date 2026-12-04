import 'package:flutter_test/flutter_test.dart';

import 'package:dorak/data/mock_data.dart';
import 'package:dorak/main.dart';

void main() {
  test('queue: join, wait estimate, done promotes next', () {
    final m = machineById('drk-01')!;
    final before = m.queue.length;
    m.join(kMe);
    expect(m.queue.last, kMe);
    expect(m.waitFor(before), m.currentRemaining + before * m.turnMinutes);
    m.leave(kMe);
    expect(m.queue.length, before);
    final next = m.queue.first;
    m.done();
    expect(m.currentUser, next);
    expect(m.currentRemaining, m.turnMinutes);
  });

  testWidgets('dashboard renders and opens a machine', (tester) async {
    await tester.pumpWidget(const DorakApp());
    expect(find.text('Dorak'), findsOneWidget);
    await tester.tap(find.text('Leg Press'));
    await tester.pumpAndSettle();
    expect(find.text('Start now'), findsOneWidget);
  });
}
