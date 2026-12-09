import 'package:dorak/ui/splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host({bool reduceMotion = false, VoidCallback? onDone}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: SplashIntro(onDone: onDone),
    ),
  );

  testWidgets('loads the bar, stamps the name, then hands over once', (
    tester,
  ) async {
    var done = 0;
    await tester.pumpWidget(host(onDone: () => done++));
    Opacity name() => tester.widget<Opacity>(
      find.ancestor(of: find.text('DORAK'), matching: find.byType(Opacity)),
    );
    expect(name().opacity, 0); // first frame: the system splash's empty bar
    await tester.pump(const Duration(milliseconds: 600));
    expect(name().opacity, 0); // plates still landing
    await tester.pump(const Duration(milliseconds: 800));
    expect(name().opacity, 1);
    expect(done, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(done, 1);
  });

  testWidgets('reduced motion shows the loaded bar and name at once', (
    tester,
  ) async {
    var done = 0;
    await tester.pumpWidget(host(reduceMotion: true, onDone: () => done++));
    await tester.pump();
    final name = tester.widget<Opacity>(
      find.ancestor(of: find.text('DORAK'), matching: find.byType(Opacity)),
    );
    expect(name.opacity, 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(done, 1);
  });
}
