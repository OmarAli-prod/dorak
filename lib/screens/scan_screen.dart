import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../domain/machine_code.dart';
import '../domain/wait_estimator.dart';
import '../models/machine.dart';
import '../providers/machine_detail_provider.dart';
import '../providers/machine_list_provider.dart';
import '../providers/qr_provider.dart';
import '../providers/read_status.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';
import 'machine_detail_screen.dart';
import 'qr_camera_view.dart';

typedef ScannerBuilder = Widget Function(
  BuildContext context,
  ValueChanged<String> onCode,
  ValueChanged<Object> onError,
);

enum _Phase { scanning, resolving, failed, found }

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, this.scannerBuilder});

  final ScannerBuilder? scannerBuilder;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  _Phase _phase = _Phase.scanning;
  int _shakes = 0;
  String? _resolvingLabel;

  // The sticker still in view after a sheet closes must not reopen it at once.
  String? _lastPayload;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);
  static const _cooldown = Duration(milliseconds: 2500);

  void _haptic(Future<void> Function() feedback) {
    if (settings.vibrate) feedback();
  }

  Future<void> _scan(String payload) async {
    if (!mounted || _phase != _Phase.scanning) return;
    if (payload == _lastPayload &&
        DateTime.now().difference(_lastAt) < _cooldown) {
      return;
    }
    _lastPayload = payload;
    _lastAt = DateTime.now();
    _haptic(HapticFeedback.selectionClick);
    setState(() {
      _phase = _Phase.resolving;
      _resolvingLabel = payload.startsWith(machineQrPrefix)
          ? 'Looking up ${payload.substring(machineQrPrefix.length)}…'
          : 'Reading code…';
    });
    final id = await context.read<QrProvider>().resolvePayload(payload);
    if (!mounted) return;
    if (id == null) {
      _haptic(HapticFeedback.heavyImpact);
      setState(() {
        _phase = _Phase.failed;
        _shakes++;
      });
      return;
    }
    _haptic(HapticFeedback.mediumImpact);
    await _preview(id);
  }

  Future<void> _preview(String machineId) async {
    setState(() => _phase = _Phase.found);
    settings.rememberMachine(machineId);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MachineScope(
        machineId: machineId,
        child: const MachinePreviewSheet(),
      ),
    );
    if (!mounted) return;
    _lastAt = DateTime.now();
    setState(() => _phase = _Phase.scanning);
  }

  void _scanAgain() {
    context.read<QrProvider>().clearError();
    // A different sticker can be read immediately; the same one after a beat.
    _lastAt = DateTime.now();
    setState(() => _phase = _Phase.scanning);
  }

  void _scannerError(Object error) {
    if (!mounted) return;
    context.read<QrProvider>().showScannerError(scannerErrorMessage(error));
    setState(() => _phase = _Phase.failed);
  }

  Future<void> _enterCode() async {
    final qr = context.read<QrProvider>();
    qr.clearError();
    setState(() => _phase = _Phase.found);
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          ChangeNotifierProvider.value(value: qr, child: const _CodeSheet()),
    );
    if (!mounted) return;
    if (id == null) {
      setState(() => _phase = _Phase.scanning);
      return;
    }
    await _preview(id);
  }

  @override
  Widget build(BuildContext context) {
    final qr = context.watch<QrProvider>();
    final p = Plates.of(context);
    final frameColor = switch (_phase) {
      _Phase.failed => p.red,
      _Phase.resolving => p.yellow,
      _Phase.found => p.green,
      _Phase.scanning => Colors.white,
    };

    return ColoredBox(
      color: cameraGround,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = (box.biggest.shortestSide * 0.66).clamp(180.0, 320.0);
          final frame = Rect.fromCenter(
            center: Offset(box.maxWidth / 2, box.maxHeight * 0.42),
            width: side,
            height: side,
          );
          return Stack(
            children: [
              Positioned.fill(
                child:
                    widget.scannerBuilder?.call(
                      context,
                      _scan,
                      _scannerError,
                    ) ??
                    QrCameraView(
                      onCode: _scan,
                      onError: _scannerError,
                      scanWindow: frame,
                    ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  // Wrong code: a short decaying shake. Looking up / found:
                  // the frame tightens onto the code.
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(_shakes),
                    tween: Tween(begin: 0, end: 1),
                    duration: motion(context, _shakes == 0 ? 0 : 380),
                    builder: (context, shake, _) =>
                        TweenAnimationBuilder<double>(
                          tween: Tween(
                            end: switch (_phase) {
                              _Phase.found => 0.9,
                              _Phase.resolving => 0.95,
                              _ => 1.0,
                            },
                          ),
                          duration: motion(context, 220),
                          curve: easeOut,
                          builder: (context, scale, _) =>
                              TweenAnimationBuilder<Color?>(
                                tween: ColorTween(end: frameColor),
                                duration: motion(context, 200),
                                builder: (context, color, _) => CustomPaint(
                                  painter: _FramePainter(
                                    frame: Rect.fromCenter(
                                      center: frame.center.translate(
                                        math.sin(shake * math.pi * 6) *
                                            (1 - shake) *
                                            10,
                                        0,
                                      ),
                                      width: frame.width * scale,
                                      height: frame.height * scale,
                                    ),
                                    color: color!,
                                  ),
                                ),
                              ),
                        ),
                  ),
                ),
              ),
              Positioned(
                left: 20,
                right: 72,
                top: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan a machine',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Point at the QR sticker on the machine.',
                          style: archivo(
                            14,
                            FontWeight.w500,
                          ).copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_phase == _Phase.resolving)
                Positioned.fromRect(
                  rect: frame,
                  child: Center(
                    child: _Pill(
                      leading: const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      ),
                      text: _resolvingLabel ?? 'Looking up…',
                    ),
                  ),
                ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: AnimatedSwitcher(
                  duration: motion(context, 220),
                  switchInCurve: easeOut,
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.08),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: _phase == _Phase.failed && qr.errorMessage != null
                      ? _ErrorCard(
                          key: const ValueKey('error'),
                          kind: qr.error,
                          message: qr.errorMessage!,
                          onScanAgain: _scanAgain,
                          onEnterCode: _enterCode,
                        )
                      : Column(
                          key: const ValueKey('idle'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_phase == _Phase.scanning)
                              const _Pill(
                                text: 'Align the QR code inside the frame',
                                dark: true,
                              ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.black,
                                ),
                                onPressed: _phase == _Phase.resolving
                                    ? null
                                    : _enterCode,
                                icon: const Glyph(DorakGlyph.hash, size: 20),
                                label: const Text('Enter code instead'),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.leading, this.dark = false});
  final String text;
  final Widget? leading;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: ShapeDecoration(
      color: dark ? Colors.black54 : Colors.white,
      shape: const StadiumBorder(),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 10)],
        Flexible(
          child: Text(
            text,
            style: archivo(
              14,
              FontWeight.w600,
            ).copyWith(color: dark ? Colors.white : Colors.black),
          ),
        ),
      ],
    ),
  );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    super.key,
    required this.kind,
    required this.message,
    required this.onScanAgain,
    required this.onEnterCode,
  });
  final QrError? kind;
  final String message;
  final VoidCallback onScanAgain;
  final VoidCallback onEnterCode;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final title = switch (kind) {
      QrError.notDorak => 'Not a Dorak code',
      QrError.invalidCode => 'Check the code',
      QrError.notFound => 'Machine not found',
      QrError.network => 'No connection',
      QrError.camera => 'Camera unavailable',
      null => 'Something went wrong',
    };
    return Semantics(
      liveRegion: true,
      child: Material(
        color: t.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Glyph(DorakGlyph.alert, size: 22, color: p.redInk),
                  const SizedBox(width: 10),
                  Text(title, style: t.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 6),
              Text(message, style: t.textTheme.bodyMedium),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onScanAgain,
                      icon: const Glyph(DorakGlyph.scanFrame, size: 20),
                      label: const Text('Scan again'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onEnterCode,
                      child: const Text('Enter code'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Darkens around the frame and draws rounded corner brackets.
class _FramePainter extends CustomPainter {
  _FramePainter({required this.frame, required this.color});
  final Rect frame;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(frame, const Radius.circular(28));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Offset.zero & size),
        Path()..addRRect(hole),
      ),
      Paint()..color = const Color(0x8C000000),
    );
    final arm = frame.width * 0.18;
    const r = 28.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final f = frame;
    for (final (o, dx, dy) in [
      (f.topLeft, 1.0, 1.0),
      (f.topRight, -1.0, 1.0),
      (f.bottomRight, -1.0, -1.0),
      (f.bottomLeft, 1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(o.dx, o.dy + dy * (r + arm))
          ..lineTo(o.dx, o.dy + dy * r)
          ..arcToPoint(
            Offset(o.dx + dx * r, o.dy),
            radius: const Radius.circular(r),
            clockwise: dx * dy > 0,
          )
          ..lineTo(o.dx + dx * (r + arm), o.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.frame != frame || old.color != color;
}

/// Typed-code entry with inline validation and a loading button.
class _CodeSheet extends StatefulWidget {
  const _CodeSheet();
  @override
  State<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends State<_CodeSheet> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Chips for recently opened machines: one tap instead of typing a code
  /// off a scuffed sticker. Names come from the live list when it has them.
  List<Widget> _recent(BuildContext context, bool pending) {
    final ids = settings.recentMachines;
    if (ids.isEmpty) return const [];
    final known = {
      for (final m
          in context.read<MachineListProvider?>()?.machines ??
              const <Machine>[])
        m.id: m,
    };
    final t = Theme.of(context);
    return [
      Text('Recent', style: t.textTheme.labelLarge),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final id in ids)
            ActionChip(
              avatar: known[id] == null
                  ? null
                  : Glyph(equipmentGlyph(known[id]!), size: 18),
              label: Text(known[id] == null ? id : '${known[id]!.name} · $id'),
              onPressed: pending
                  ? null
                  : () {
                      _code.text = id;
                      _submit();
                    },
            ),
        ],
      ),
      const SizedBox(height: 18),
    ];
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final id = await context.read<QrProvider>().resolveCode(_code.text);
    if (id != null && mounted) Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final qr = context.watch<QrProvider>();
    final t = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Enter machine code', style: t.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Printed under the QR sticker on every machine.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            ..._recent(context, qr.pending),
            TextFormField(
              controller: _code,
              autofocus: true,
              enabled: !qr.pending,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              onChanged: (_) => qr.clearError(),
              onFieldSubmitted: (_) => _submit(),
              style: archivo(20, FontWeight.w700, width: 90, tabular: true),
              decoration: InputDecoration(
                labelText: 'Machine code',
                // An example from this gym's own catalog, when it has loaded.
                hintText: context
                    .read<MachineListProvider?>()
                    ?.machines
                    .firstOrNull
                    ?.id,
                errorText: qr.errorMessage,
                errorMaxLines: 3,
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Glyph(DorakGlyph.hash, size: 22),
                ),
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Enter the code printed under the QR sticker'
                  : null,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: qr.pending ? null : _submit,
                child: qr.pending
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: t.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text('Looking up…'),
                        ],
                      )
                    : const Text('Open machine'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What a scan lands on: the machine at a glance, with its one action.
class MachinePreviewSheet extends StatelessWidget {
  const MachinePreviewSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<MachineDetailProvider>();
    final machine = detail.machine;
    final t = Theme.of(context);
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: AnimatedSize(
        duration: motion(context, 220),
        curve: easeOut,
        alignment: Alignment.topCenter,
        child: switch (detail.status) {
          ReadStatus.loading => const Skeleton(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Bone(width: 56, height: 56, radius: 99),
                    SizedBox(width: 14),
                    Expanded(child: Bone(height: 24)),
                  ],
                ),
                SizedBox(height: 20),
                Bone(height: 90, radius: 16),
                SizedBox(height: 20),
                Bone(height: 56, radius: 99),
              ],
            ),
          ),
          ReadStatus.ready when machine != null => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Plates.of(context).status(machine.status).fill,
                      shape: BoxShape.circle,
                    ),
                    child: Glyph(
                      equipmentGlyph(machine),
                      size: 28,
                      color: Plates.of(context).status(machine.status).on,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(machine.name, style: t.textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            StatusBadge(status: machine.status),
                            const SizedBox(width: 8),
                            CodeStamp(machine.id),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text('Estimated wait', style: muted),
              const SizedBox(height: 4),
              WaitStamp(
                seconds: estimateWaitSeconds(
                  machine,
                  now: LiveClock.of(context),
                ),
                size: 44,
              ),
              const SizedBox(height: 14),
              PlateSleeve(machine: machine, large: true, maxPlates: 7),
              const SizedBox(height: 20),
              const MachineActions(),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: () {
                    final nav = Navigator.of(context)..pop();
                    nav.push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            MachineDetailScreen(machineId: machine.id),
                      ),
                    );
                  },
                  child: const Text('Open details'),
                ),
              ),
            ],
          ),
          _ => FeedbackView(
            glyph: DorakGlyph.alert,
            title: detail.status == ReadStatus.empty
                ? 'Machine not found.'
                : 'Could not load this machine.',
            action: FilledButton(
              onPressed: detail.retry,
              child: const Text('Retry'),
            ),
          ),
        },
      ),
    );
  }
}
