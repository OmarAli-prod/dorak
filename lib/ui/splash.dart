import 'package:flutter/material.dart';

import '../theme.dart';
import 'kit.dart';

/// Matte rubber black: the launcher icon's ground and the splash's.
const splashGround = Color(0xFF141613);

/// The cold-start intro. Android's own splash shows the empty bar
/// (res/drawable/splash_bar.xml); this first frame draws the same bar in the
/// same place, then loads the four status plates on, heaviest first, and
/// stamps the name. Seen once per launch, so it may take a moment of delight;
/// with reduced motion it shows the loaded bar at once.
class SplashIntro extends StatefulWidget {
  const SplashIntro({super.key, this.onDone});

  /// Called once the plates and name have landed.
  final VoidCallback? onDone;

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro>
    with SingleTickerProviderStateMixin {
  // 1.3 s: plates 120–930 ms, name 860–1160 ms, a beat to read it.
  static const _totalMs = 1300;
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _totalMs),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_intro.isAnimating || _intro.isCompleted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _intro.value = 1;
      Future<void>.delayed(const Duration(milliseconds: 300), _finish);
    } else {
      _intro.forward().whenComplete(_finish);
    }
  }

  void _finish() {
    if (mounted) widget.onDone?.call();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  /// 0→1 progress of a step running [startMs]..[startMs + ms].
  double _step(int startMs, int ms) {
    final t = (_intro.value * _totalMs - startMs) / ms;
    return easeOut.transform(t.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: splashGround,
    child: AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        // Plates 150 ms apart, each sliding the whole way from the open end
        // of the bar; the farther it travels, the longer it takes.
        final plates = [
          for (var i = 0; i < 4; i++)
            _step(120 + i * 150, _BarPainter.travelMs(i)),
        ];
        final name = _step(860, 300);
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _BarPainter(plates)),
            // The name sits under the bar, rising into place as it fades in.
            Align(
              alignment: Alignment.center,
              child: Transform.translate(
                offset: Offset(0, 132 + 10 * (1 - name)),
                child: Opacity(
                  opacity: name,
                  // The name as plate-rim lettering: the condensed stamp
                  // face, capitals, wide tracking. Arabic name beneath.
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'DORAK',
                        style: stamp(46, color: const Color(0xFFEDEFE8))
                            .copyWith(
                              letterSpacing: 46 * 0.16,
                              // Above MaterialApp: no inherited text style.
                              decoration: TextDecoration.none,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'دورك',
                        textDirection: TextDirection.rtl,
                        style: archivo(18, FontWeight.w700).copyWith(
                          color: const Color(0xFF9BA095),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The bar on the icon's 108-unit grid, at the system splash's 288 dp size
/// and centered on screen like it, so the handover is invisible.
class _BarPainter extends CustomPainter {
  _BarPainter(this.plates);

  /// Landing progress of each plate, heaviest first.
  final List<double> plates;

  static const _plates = [
    // x, y, w, h, color: the launcher icon's plates.
    (34.0, 32.0, 9.0, 44.0, Color(0xFF7CB701)),
    (45.0, 36.0, 9.0, 36.0, Color(0xFFF2C230)),
    (56.0, 39.0, 9.0, 30.0, Color(0xFFD8342C)),
    (67.0, 42.0, 9.0, 24.0, Color(0xFF4A86EA)),
  ];

  /// Where plates start: threaded on just past the open end of the sleeve.
  static const _start = 92.0;

  /// Slide time for plate [i], from its trip length on the 108-unit grid.
  static int travelMs(int i) => (260 + (_start - _plates[i].$1) * 4).round();

  @override
  void paint(Canvas canvas, Size size) {
    const unit = 288 / 108;
    canvas
      ..translate(size.width / 2 - 54 * unit, size.height / 2 - 54 * unit)
      ..scale(unit);
    RRect box(double x, double y, double w, double h, double r) =>
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

    canvas
      ..drawRRect(
        box(24, 51.5, 62, 5, 2.5),
        Paint()..color = const Color(0xFF6E746B),
      )
      ..drawRRect(
        box(26, 45, 5, 18, 2),
        Paint()..color = const Color(0xFFB9BDB3),
      );
    for (var i = 0; i < _plates.length; i++) {
      final t = plates[i];
      if (t <= 0) continue;
      final (x, y, w, h, color) = _plates[i];
      // Slides from the open end down the sleeve to the collar side. Solid
      // almost at once, so it reads as sliding, not fading.
      final at = _start + (x - _start) * t;
      canvas.drawRRect(
        box(at, y, w, h, 3),
        Paint()..color = color.withValues(alpha: (t * 8).clamp(0.0, 1.0)),
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      !identical(old.plates, plates) &&
      List.generate(4, (i) => old.plates[i] != plates[i]).contains(true);
}
