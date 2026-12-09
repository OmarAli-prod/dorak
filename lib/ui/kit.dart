import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../models/machine.dart';
import '../theme.dart';
import 'glyphs.dart';

/// True when the system asks for reduced motion.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

Duration motion(BuildContext context, int ms) =>
    reduceMotion(context) ? Duration.zero : Duration(milliseconds: ms);

/// Strong ease-out for things entering or responding.
const easeOut = Cubic(0.23, 1, 0.32, 1);

/// Equipment drawing for a machine: name keywords first, then muscle group.
DorakGlyph equipmentGlyph(Machine machine) {
  final name = machine.name.toLowerCase();
  if (name.contains('tread') || name.contains('bike')) {
    return DorakGlyph.treadmill;
  }
  if (name.contains('squat')) return DorakGlyph.squatRack;
  if (name.contains('pulldown') || name.contains('row')) {
    return DorakGlyph.pulldown;
  }
  if (name.contains('bench') || name.contains('incline')) {
    return DorakGlyph.bench;
  }
  if (name.contains('shoulder')) return DorakGlyph.shoulderPress;
  return switch (machine.muscleGroup.toLowerCase()) {
    'chest' => DorakGlyph.bench,
    'back' => DorakGlyph.pulldown,
    'legs' => DorakGlyph.squatRack,
    'shoulders' => DorakGlyph.shoulderPress,
    'arms' => DorakGlyph.dumbbell,
    'cardio' => DorakGlyph.treadmill,
    _ => DorakGlyph.plate,
  };
}

/// Filled plate-color pill: shape glyph + word, never color alone.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.large = false});
  final MachineStatus status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = Plates.of(context).status(status);
    return AnimatedContainer(
      duration: motion(context, 200),
      curve: easeOut,
      padding: EdgeInsets.fromLTRB(
        large ? 8 : 6,
        large ? 5 : 3,
        large ? 12 : 9,
        large ? 5 : 3,
      ),
      decoration: ShapeDecoration(color: c.fill, shape: const StadiumBorder()),
      child: AnimatedSize(
        duration: motion(context, 200),
        curve: easeOut,
        child: AnimatedSwitcher(
          duration: motion(context, 180),
          child: Row(
            key: ValueKey(status),
            mainAxisSize: MainAxisSize.min,
            children: [
              Glyph(statusGlyph(status), size: large ? 16 : 14, color: c.on),
              SizedBox(width: large ? 6 : 4),
              Text(
                statusLabel(status),
                style: archivo(
                  large ? 14 : 12.5,
                  FontWeight.w700,
                ).copyWith(color: c.on),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "~12 min" set as a stamped plate rim: big condensed number, small unit.
class WaitStamp extends StatelessWidget {
  const WaitStamp({
    super.key,
    required this.seconds,
    this.size = 30,
    this.color,
  });
  final int seconds;
  final double size;
  final Color? color;

  static String label(int seconds) =>
      seconds == 0 ? 'No wait' : '~${(seconds + 59) ~/ 60} min';

  @override
  Widget build(BuildContext context) {
    final ink = color ?? Theme.of(context).colorScheme.onSurface;
    if (seconds == 0) {
      return Roll(
        id: 0,
        value: 0,
        child: Text(
          'NO WAIT',
          semanticsLabel: 'No wait',
          style: stamp(size, color: color ?? Plates.of(context).greenInk),
        ),
      );
    }
    final minutes = (seconds + 59) ~/ 60;
    return Roll(
      id: minutes,
      value: minutes,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '~$minutes',
              style: stamp(size, color: ink),
            ),
            TextSpan(
              text: ' MIN',
              style: stamp(size * 0.5, color: ink.withValues(alpha: 0.72)),
            ),
          ],
        ),
        semanticsLabel: 'About $minutes minutes wait',
      ),
    );
  }
}

/// Machine code printed like the sticker under the QR.
class CodeStamp extends StatelessWidget {
  const CodeStamp(this.code, {super.key});
  final String code;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: t.colorScheme.outline)),
      ),
      child: Text(
        code,
        style: archivo(
          11.5,
          FontWeight.w700,
          width: 80,
          letterSpacing: 0.4,
          tabular: true,
        ).copyWith(color: t.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Strong ease-in-out for things moving along the bar.
const easeInOut = Cubic(0.77, 0, 0.175, 1);

/// The signature: a machine's line drawn as plates loaded on a bar sleeve.
/// First plate is whoever is on the machine; each later plate is one person
/// waiting. Your plate is blue. An empty sleeve means the machine is free.
///
/// Plates are keyed by member, so queue changes read physically: a joiner's
/// plate slides on from the end, a finisher's plate lifts off, and everyone
/// behind slides one slot toward the collar, the next plate growing into the
/// "on it" plate.
class PlateSleeve extends StatefulWidget {
  const PlateSleeve({
    super.key,
    required this.machine,
    this.memberId,
    this.large = false,
    this.maxPlates = 7,
  });

  final Machine machine;
  final String? memberId;
  final bool large;
  final int maxPlates;

  @override
  State<PlateSleeve> createState() => _PlateSleeveState();
}

typedef _Plate = ({String key, bool onIt, bool you, String? mark});

class _PlateSleeveState extends State<PlateSleeve> {
  late List<_Plate> _plates = _read(widget.machine);
  // Plates present on first build appear in place; only later ones slide on.
  late final Set<String> _initial = {for (final p in _plates) p.key};
  final _leaving = <({_Plate plate, double x, int id})>[];
  int _leaveId = 0;

  List<_Plate> _read(Machine m) => [
    if (m.occupant != null)
      (
        key: m.occupant!.memberId,
        onIt: true,
        you: m.occupant!.memberId == widget.memberId,
        mark: null,
      ),
    for (var i = 0; i < m.waiting.length; i++)
      (
        key: m.waiting[i].memberId,
        onIt: false,
        you: m.waiting[i].memberId == widget.memberId,
        mark: '${i + 1}',
      ),
  ];

  double get _w => widget.large ? 22 : 7;
  double get _gap => widget.large ? 5 : 2.5;
  double get _start => (widget.large ? 10 : 4) + _gap + (widget.large ? 4 : 2);
  double _x(int i) => _start + i * (_w + _gap);

  @override
  void didUpdateWidget(PlateSleeve old) {
    super.didUpdateWidget(old);
    final next = _read(widget.machine);
    final keep = {for (final p in next) p.key};
    final shown = _plates.take(widget.maxPlates).toList();
    for (var i = 0; i < shown.length; i++) {
      if (!keep.contains(shown[i].key)) {
        final id = ++_leaveId;
        _leaving.add((plate: shown[i], x: _x(i), id: id));
        Future.delayed(const Duration(milliseconds: 260), () {
          if (mounted) setState(() => _leaving.removeWhere((l) => l.id == id));
        });
      }
    }
    _plates = next;
  }

  @override
  Widget build(BuildContext context) {
    final p = Plates.of(context);
    final t = Theme.of(context);
    final large = widget.large;
    final h = large ? 76.0 : 26.0;
    final radius = BorderRadius.circular(large ? 6 : 2.5);
    final move = motion(context, 340);
    final shown = _plates.take(widget.maxPlates).toList();
    final overflow = _plates.length - shown.length;
    final count = widget.machine.waiting.length;

    ({Color fill, Color on}) colors(_Plate plate) => plate.you
        ? (fill: p.blue, on: p.onBlue)
        : plate.onIt
        ? (fill: p.yellow, on: p.onYellow)
        : (fill: p.red, on: p.onRed);

    Widget face(_Plate plate) {
      final c = colors(plate);
      return AnimatedContainer(
        duration: move,
        curve: easeInOut,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.fill, borderRadius: radius),
        child: !large
            ? null
            : AnimatedSwitcher(
                duration: motion(context, 180),
                child: Text(
                  plate.onIt ? (plate.you ? 'YOU' : '') : plate.mark ?? '',
                  key: ValueKey('${plate.onIt}${plate.mark}'),
                  style: stamp(plate.onIt ? 11 : 17, color: c.on),
                ),
              ),
      );
    }

    return Semantics(
      label: widget.machine.occupant == null
          ? 'Free, nobody on it'
          : count == 0
          ? 'In use, nobody waiting'
          : '$count waiting after the current turn',
      child: SizedBox(
        height: h,
        // Fixed height: intrinsic-height rows never need to measure inside,
        // so the bar can read its own width for the slide-on distance.
        child: LayoutBuilder(
          builder: (context, bar) => Stack(
            clipBehavior: Clip.none,
            children: [
              // Sleeve and collar.
              Positioned.fill(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: large ? 8 : 3,
                    decoration: ShapeDecoration(
                      color: p.sleeve,
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: (h - (large ? 30 : 11)) / 2,
                child: Container(
                  width: large ? 10 : 4,
                  height: large ? 30 : 11,
                  decoration: BoxDecoration(
                    color: t.colorScheme.onSurface,
                    borderRadius: BorderRadius.circular(large ? 3 : 1.5),
                  ),
                ),
              ),
              // Free: an outlined slot where the first plate would go.
              AnimatedPositioned(
                duration: move,
                curve: easeOut,
                left: _x(0),
                top: h * 0.1,
                width: _w,
                height: h * 0.8,
                child: AnimatedOpacity(
                  duration: motion(context, 200),
                  // A broken machine has no open slot to offer.
                  opacity: shown.isEmpty && !widget.machine.outOfOrder ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      border: Border.all(
                        color: p.greenInk,
                        width: large ? 2.5 : 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              // Plates lifting off.
              for (final l in _leaving)
                Positioned(
                  key: ValueKey('leave-${l.id}'),
                  left: l.x,
                  top: l.plate.onIt ? 0 : h * 0.1,
                  width: _w,
                  height: l.plate.onIt ? h : h * 0.8,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: motion(context, 240),
                    curve: easeOut,
                    builder: (context, v, child) => Opacity(
                      opacity: 1 - v,
                      child: Transform.translate(
                        offset: Offset(0, -h * 0.35 * v),
                        child: child,
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors(l.plate).fill,
                        borderRadius: radius,
                      ),
                    ),
                  ),
                ),
              // Plates on the bar, sliding to their slot.
              for (var i = 0; i < shown.length; i++)
                AnimatedPositioned(
                  key: ValueKey(shown[i].key),
                  duration: move,
                  curve: easeInOut,
                  left: _x(i),
                  top: shown[i].onIt ? 0 : h * 0.1,
                  width: _w,
                  height: shown[i].onIt ? h : h * 0.8,
                  child: _initial.contains(shown[i].key)
                      ? face(shown[i])
                      // Threaded on at the open end, slid down to its place.
                      : _PlateIn(
                          distance: math.max(_w * 2, bar.maxWidth - _w - _x(i)),
                          child: face(shown[i]),
                        ),
                ),
              if (overflow > 0)
                AnimatedPositioned(
                  duration: move,
                  curve: easeInOut,
                  left: _x(shown.length) + 2,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Text(
                      '+$overflow',
                      style: stamp(large ? 22 : 14, color: p.redInk),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plate threaded onto the open end of the sleeve and slid down it to its
/// place, once. Longer trips take a little longer, like a real plate; it is
/// solid almost at once so it reads as sliding, not fading.
class _PlateIn extends StatelessWidget {
  const _PlateIn({required this.child, required this.distance});
  final Widget child;
  final double distance;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: motion(context, (240 + distance * 1.2).clamp(260, 520).round()),
    curve: easeOut,
    builder: (context, v, child) => Opacity(
      opacity: (v * 6).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(distance * (1 - v), 0),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Rolls its child up or down when [id] changes, like a counter wheel.
class Roll extends StatefulWidget {
  const Roll({super.key, required this.id, required this.child, this.value});
  final Object id;
  final Widget child;

  /// Numeric value used to pick the direction; rolls up when it grows.
  final num? value;

  @override
  State<Roll> createState() => _RollState();
}

class _RollState extends State<Roll> {
  bool _up = true;

  @override
  void didUpdateWidget(Roll old) {
    super.didUpdateWidget(old);
    if (widget.value != null && old.value != null) {
      _up = widget.value! >= old.value!;
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motion(context, 220),
    switchInCurve: easeOut,
    switchOutCurve: easeOut,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.centerLeft,
      clipBehavior: Clip.none,
      children: [...previous, ?current],
    ),
    transitionBuilder: (child, a) {
      final incoming = child.key == ValueKey(widget.id);
      final from = (_up ? 1 : -1) * (incoming ? 0.5 : -0.5);
      return FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: Offset(0, from), end: Offset.zero).animate(a),
          child: child,
        ),
      );
    },
    child: KeyedSubtree(key: ValueKey(widget.id), child: widget.child),
  );
}

/// Scales slightly while pressed so taps feel heard.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: motion(context, _down ? 110 : 180),
      curve: easeOut,
      child: widget.child,
    ),
  );
}

/// Empty, error and blocked states: drawn glyph, plain title, the recovery.
class FeedbackView extends StatelessWidget {
  const FeedbackView({
    super.key,
    required this.glyph,
    required this.title,
    this.message,
    this.action,
    this.secondary,
    this.tone,
  });

  final DorakGlyph glyph;
  final String title;
  final String? message;
  final Widget? action;
  final Widget? secondary;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = tone ?? t.colorScheme.onSurfaceVariant;
    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Glyph(glyph, size: 30, color: c),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                textAlign: TextAlign.center,
                style: t.textTheme.titleLarge,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 22), action!],
              if (secondary != null) ...[const SizedBox(height: 4), secondary!],
            ],
          ),
        ),
      ),
    );
    return content;
  }
}

/// Placeholder block shaped like the content it stands in for.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});
  final Widget child;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.45,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 0.7;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: FadeTransition(
      opacity: _c,
      child: ExcludeSemantics(child: widget.child),
    ),
  );
}

class Bone extends StatelessWidget {
  const Bone({super.key, this.width, required this.height, this.radius = 8});
  final double? width;
  final double height;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Snackbar with a leading glyph; errors get the red ink glyph.
void showNotice(
  BuildContext context,
  String message, {
  bool error = false,
  SnackBarAction? action,
  DorakGlyph? glyph,
}) {
  final p = Plates.of(context);
  final t = Theme.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        action: action,
        content: Row(
          children: [
            Glyph(
              glyph ?? (error ? DorakGlyph.alert : DorakGlyph.check),
              size: 20,
              color: error ? p.redInk : p.green,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(message, style: t.snackBarTheme.contentTextStyle),
            ),
          ],
        ),
      ),
    );
}

/// Ticks every 15 seconds so wait countdowns stay current. Widgets that
/// read [LiveClock.of] rebuild on each tick; nothing else does.
class LiveClock extends StatefulWidget {
  const LiveClock({super.key, required this.child});
  final Widget child;

  /// Time source; tests pin it to a fixed instant.
  @visibleForTesting
  static DateTime Function() source = DateTime.now;

  static DateTime of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ClockScope>()?.now ??
      source();

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  late DateTime _now = LiveClock.source();
  late final Timer _timer = Timer.periodic(
    const Duration(seconds: 15),
    (_) => setState(() => _now = LiveClock.source()),
  );

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ClockScope(now: _now, child: widget.child);
}

class _ClockScope extends InheritedWidget {
  const _ClockScope({required this.now, required super.child});
  final DateTime now;
  @override
  bool updateShouldNotify(_ClockScope old) => old.now != now;
}

/// A strip above every screen while [offline] holds true for more than a
/// moment, so nobody walks over for a place in a line that has moved on.
/// The short delay skips the cache-first snapshot at every app start.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key, required this.offline, required this.child});
  final ValueListenable<bool> offline;
  final Widget child;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  bool _show = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    widget.offline.addListener(_changed);
    _changed();
  }

  void _changed() {
    _wait?.cancel();
    if (!widget.offline.value) {
      if (_show) setState(() => _show = false);
      return;
    }
    _wait = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    widget.offline.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    return Column(
      children: [
        AnimatedSize(
          duration: motion(context, 220),
          curve: easeOut,
          child: !_show
              ? const SizedBox(width: double.infinity)
              : Material(
                  color: t.colorScheme.surfaceContainerHighest,
                  child: SafeArea(
                    bottom: false,
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                        child: Row(
                          children: [
                            Glyph(
                              DorakGlyph.alert,
                              size: 18,
                              color: p.yellowInk,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                "Offline. Showing the last queue we saw; "
                                "it updates when you're back.",
                                style: t.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        Expanded(
          // The strip already sits below the status bar.
          child: MediaQuery.removePadding(
            context: context,
            removeTop: _show,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}
