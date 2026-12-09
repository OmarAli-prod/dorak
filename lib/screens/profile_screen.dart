import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../main.dart' show standings;
import '../domain/done_queue.dart';
import '../domain/leave_queue.dart';
import '../models/machine.dart';
import '../providers/machine_list_provider.dart';
import '../providers/member_provider.dart';
import '../providers/read_status.dart';
import '../repositories/queue_repository.dart';
import '../services/activity_log.dart';
import '../services/member_identity_service.dart';
import '../services/push_service.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';
import 'machine_detail_screen.dart';

/// The member's own plate: where they stand right now, what they have done
/// this week, whether alerts will reach them, and the name on their plate.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onScan});

  /// Opens the Scan tab from the "not in a line" state.
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final member = context.watch<MemberProvider>();
    final identity = member.identity;
    // Optional so the screen also works where no machine list is provided.
    final list = context.watch<MachineListProvider?>();
    final lines = identity == null || list == null
        ? null
        : _Lines.of(list, identity.memberId);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 30, bottom: 10),
      child: Text(text, style: t.textTheme.titleMedium),
    );

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Text('Profile', style: t.textTheme.headlineMedium),
              const SizedBox(height: 16),
              if (member.status == MemberStatus.loading)
                const Skeleton(child: Bone(height: 150, radius: 20))
              else if (member.status == MemberStatus.error && identity == null)
                Card(
                  child: FeedbackView(
                    glyph: DorakGlyph.alert,
                    tone: p.redInk,
                    title: 'Could not load your profile.',
                    message:
                        'Your member ID could not be read from this '
                        'device.',
                    action: FilledButton.icon(
                      onPressed: member.load,
                      icon: const Glyph(DorakGlyph.refresh, size: 20),
                      label: const Text('Retry profile'),
                    ),
                  ),
                )
              else ...[
                _Hero(name: identity?.displayName, lines: lines),
                if (list != null && identity != null) ...[
                  heading('Your lines'),
                  _LinesView(
                    list: list,
                    lines: lines!,
                    memberId: identity.memberId,
                    onScan: onScan,
                  ),
                ],
                heading('Last 7 days'),
                const _Week(),
                heading('Alerts'),
                const _AlertsRow(),
                const SizedBox(height: 30),
                if (identity != null) _IdRow(identity.memberId),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the name editor; resolves true once a name is saved.
Future<bool> editName(BuildContext context) async {
  final member = context.read<MemberProvider>();
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        ChangeNotifierProvider.value(value: member, child: const _NameSheet()),
  );
  if (saved == true && context.mounted) {
    showNotice(context, 'Display name saved.');
  }
  return saved == true;
}

/// The machines the member is on or waiting for, on-it first.
typedef _Line = ({Machine machine, int place});

extension type _Lines(List<_Line> items) {
  static _Lines of(MachineListProvider list, String memberId) {
    final at = standings(list.machines, memberId);
    return _Lines(
      [
        for (final m in list.machines)
          if (at[m.id] case final place?) (machine: m, place: place),
      ]..sort((a, b) => a.place.compareTo(b.place)),
    );
  }

  /// One line under the name: where the member is right now.
  String get summary => switch (items) {
    [] => 'Not in a line',
    [final only] when only.place == 0 => 'On ${only.machine.name}',
    [final only] => '#${only.place} for ${only.machine.name}',
    _ => 'In ${items.length} lines',
  };
}

String _initials(String? name) {
  final parts = (name ?? '').trim().split(RegExp(r'\s+'));
  final letters = parts.where((p) => p.isNotEmpty).take(2).map((p) => p[0]);
  return letters.join().toUpperCase();
}

/// "member-3f9ac21e…" reads as "3F9A·C21E", like a code stamped on a plate.
String _shortId(String id) {
  final raw = (id.startsWith('member-') ? id.substring(7) : id).toUpperCase();
  return raw.length > 8 ? '${raw.substring(0, 4)}·${raw.substring(4, 8)}' : raw;
}

class _Hero extends StatelessWidget {
  const _Hero({required this.name, this.lines});
  final String? name;
  final _Lines? lines;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final summary = lines?.summary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 16),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Edit name',
              child: GestureDetector(
                onTap: () => editName(context),
                child: MemberPlate(initials: _initials(name), size: 108),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name ?? 'No name yet',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: archivo(26, FontWeight.w800, width: 88, height: 1.05)
                        .copyWith(
                          color: name == null
                              ? t.colorScheme.onSurfaceVariant
                              : t.colorScheme.onSurface,
                        ),
                  ),
                  if (summary != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      summary,
                      style: t.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: lines!.items.isEmpty
                            ? t.colorScheme.onSurfaceVariant
                            : p.blueInk,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  // No name means no joining: make setting one the action.
                  name == null
                      ? FilledButton.tonal(
                          onPressed: () => editName(context),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          child: const Text('Set your name'),
                        )
                      : TextButton(
                          onPressed: () => editName(context),
                          style: TextButton.styleFrom(
                            foregroundColor: p.blueInk,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 44),
                            alignment: Alignment.centerLeft,
                            textStyle: archivo(15, FontWeight.w700),
                          ),
                          child: const Text('Edit name'),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The member as a blue bumper plate: initials on the face, "YOU" on the rim.
/// Built like the green Dorak logo plate, so the two read as one family.
class MemberPlate extends StatelessWidget {
  const MemberPlate({super.key, required this.initials, this.size = 108});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Plates.of(context);
    final small = size < 48;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: p.blue, shape: BoxShape.circle),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              // Large plates leave a wider rim for the "YOU" stamp.
              width: size * (small ? 0.78 : 0.72),
              height: size * (small ? 0.78 : 0.72),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: p.onBlue.withValues(alpha: 0.35),
                  width: size * 0.03,
                ),
              ),
            ),
            if (!small)
              Positioned(
                bottom: size * 0.04,
                child: Text(
                  'YOU',
                  style: stamp(
                    size * 0.08,
                    color: p.onBlue.withValues(alpha: 0.85),
                  ).copyWith(letterSpacing: size * 0.012),
                ),
              ),
            // The one authored moment: a saved name re-stamps the plate.
            AnimatedSwitcher(
              duration: motion(context, 220),
              switchInCurve: easeOut,
              switchOutCurve: easeOut,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(
                  scale: Tween(begin: 0.88, end: 1.0).animate(a),
                  child: child,
                ),
              ),
              child: initials.isEmpty
                  ? Glyph(
                      DorakGlyph.person,
                      key: const ValueKey(''),
                      size: size * 0.36,
                      color: p.onBlue,
                    )
                  : Text(
                      initials,
                      key: ValueKey(initials),
                      style: archivo(
                        size * (initials.length > 1 ? 0.3 : 0.36),
                        FontWeight.w800,
                        width: 92,
                        height: 1,
                      ).copyWith(color: p.onBlue),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinesView extends StatelessWidget {
  const _LinesView({
    required this.list,
    required this.lines,
    required this.memberId,
    this.onScan,
  });
  final MachineListProvider list;
  final _Lines lines;
  final String memberId;
  final VoidCallback? onScan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    if (list.status == ReadStatus.loading) {
      return const Skeleton(child: Bone(height: 150, radius: 20));
    }
    if (list.status == ReadStatus.error) {
      return Card(
        child: ListTile(
          leading: Glyph(DorakGlyph.alert, color: p.redInk),
          title: const Text("Couldn't load your lines."),
          trailing: TextButton(
            onPressed: list.retry,
            child: const Text('Retry'),
          ),
        ),
      );
    }
    if (lines.items.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
          child: Row(
            children: [
              Glyph(DorakGlyph.plate, color: t.colorScheme.onSurfaceVariant),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Not in any line. Scan a machine to join one.',
                  style: t.textTheme.bodyMedium,
                ),
              ),
              if (onScan != null)
                TextButton(onPressed: onScan, child: const Text('Scan')),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in lines.items) ...[
          // Each card runs the machine's own live commands, so "I'm done"
          // and "Leave" behave exactly as on the machine's page.
          MachineScope(
            key: ValueKey(line.machine.id),
            machineId: line.machine.id,
            child: _LineCard(machine: line.machine, memberId: memberId),
          ),
          if (line != lines.items.last) const SizedBox(height: 10),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _leaveAll(context, lines, memberId),
          icon: const Glyph(DorakGlyph.personMinus, size: 20),
          label: const Text("I'm leaving the gym"),
        ),
      ],
    );
  }
}

/// Ends everything at once so a forgotten place never holds up a line:
/// finishes or passes turns, and leaves every line.
Future<void> _leaveAll(
  BuildContext context,
  _Lines lines,
  String memberId,
) async {
  final on = lines.items.where((l) => l.place == 0).toList();
  final waiting = lines.items.length - on.length;
  final parts = [
    if (on.isNotEmpty)
      'finish your turn on ${on.map((l) => l.machine.name).join(' and ')}',
    if (waiting > 0) 'leave $waiting ${waiting == 1 ? 'line' : 'lines'}',
  ];
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Leaving the gym?'),
      content: Text(
        'This will ${parts.join(' and ')}, so nobody waits for you.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Stay'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Plates.of(context).red,
            foregroundColor: Plates.of(context).onRed,
            minimumSize: const Size(0, 48),
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Leave everything'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  final repo = context.read<QueueRepository>();
  final done = DoneQueue(repo);
  final leave = LeaveQueue(repo);
  var failed = 0;
  for (final (:machine, :place) in lines.items) {
    try {
      if (place == 0) {
        final turn = machine.occupant!;
        await done.done(machine.id, memberId, turn.turnId);
        // Only a claimed turn was actually used.
        if (turn.claimed) {
          activity.record(
            machineId: machine.id,
            machineName: machine.name,
            start: turn.startedAt,
            end: DateTime.now(),
          );
        }
      } else {
        final entry = machine.waiting[place - 1];
        await leave.leave(machine.id, memberId, entry.entryId);
      }
    } on Object {
      failed++;
    }
  }
  if (!context.mounted) return;
  if (settings.vibrate) HapticFeedback.mediumImpact();
  showNotice(
    context,
    failed == 0
        ? "You're out of every line. See you next time."
        : "Couldn't leave $failed. Check your connection and try again.",
    error: failed > 0,
  );
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.machine, required this.memberId});
  final Machine machine;
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final onIt = machine.occupant?.memberId == memberId;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => openMachine(context, machine.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
              child: Row(
                children: [
                  Glyph(equipmentGlyph(machine), size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          machine.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.titleMedium,
                        ),
                        Text(
                          onIt
                              ? "It's yours now"
                              : '${machine.muscleGroup} · ${machine.id}',
                          style: t.textTheme.bodySmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // "Open" arrow: the back arrow, mirrored.
                  Transform.flip(
                    flipX: true,
                    child: Glyph(
                      DorakGlyph.arrowLeft,
                      size: 20,
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              children: [
                PlateSleeve(machine: machine, memberId: memberId),
                const SizedBox(height: 14),
                const MachineActions(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Seven days of finished turns as plate stacks, one plate per turn.
class _Week extends StatelessWidget {
  const _Week();

  static const _maxPlates = 8;
  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static String _time(Duration d) {
    final m = d.inMinutes;
    if (m < 60) return '$m min';
    return m % 60 == 0 ? '${m ~/ 60}h' : '${m ~/ 60}h ${m % 60}m';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: activity,
    builder: (context, _) {
      final t = Theme.of(context);
      final p = Plates.of(context);
      final now = LiveClock.of(context);
      final days = activity.perDay(now);
      final week = activity.week(now);
      final summary = week.turns == 0
          ? "No turns yet. Each time you tap I'm done, a plate lands here."
          : '${week.turns} ${week.turns == 1 ? 'turn' : 'turns'} · '
                '${_time(week.time)} on machines · '
                'mostly ${week.top}';

      Widget column(int i) {
        final count = days[i];
        final today = i == 6;
        final shown = count > _maxPlates ? _maxPlates - 1 : count;
        return Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (count > shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '+${count - shown}',
                    style: stamp(13, color: p.blueInk),
                  ),
                ),
              for (var k = 0; k < shown; k++)
                Container(
                  width: 30,
                  height: 7,
                  margin: const EdgeInsets.only(top: 2.5),
                  decoration: BoxDecoration(
                    // Past days recede; on dark ground less, or they turn murky.
                    color: today
                        ? p.blue
                        : p.blue.withValues(
                            alpha: t.brightness == Brightness.dark
                                ? 0.75
                                : 0.55,
                          ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const SizedBox(height: 6),
              Container(height: 2, color: p.sleeve),
              const SizedBox(height: 6),
              Text(
                today
                    ? 'Today'
                    : _weekdays[ActivityLog.day(now, 6 - i).weekday - 1],
                style: archivo(12, today ? FontWeight.w800 : FontWeight.w600)
                    .copyWith(
                      color: today
                          ? t.colorScheme.onSurface
                          : t.colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        );
      }

      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                label:
                    'Turns per day, oldest first: ${days.join(', ')}. '
                    '$summary',
                excludeSemantics: true,
                child: SizedBox(
                  height: 116,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [for (var i = 0; i < 7; i++) column(i)],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  summary,
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: week.turns == 0
                        ? t.colorScheme.onSurfaceVariant
                        : t.colorScheme.onSurface,
                    fontWeight: week.turns == 0 ? null : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Whether a turn alert can reach the member, and the fix when it can't.
class _AlertsRow extends StatefulWidget {
  const _AlertsRow();

  @override
  State<_AlertsRow> createState() => _AlertsRowState();
}

class _AlertsRowState extends State<_AlertsRow> {
  bool _blocked = false;
  // Re-check when returning from Android settings.
  late final _lifecycle = AppLifecycleListener(onResume: _check);

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final blocked = await push?.notificationsBlocked() ?? false;
    if (mounted && blocked != _blocked) setState(() => _blocked = blocked);
  }

  Future<void> _allow() async {
    await push?.askPermission();
    await _check();
    if (_blocked && mounted) {
      showNotice(
        context,
        'Android stopped asking. Allow notifications for Dorak in your '
        'phone settings.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final t = Theme.of(context);
      final p = Plates.of(context);
      final on = settings.turnAlerts;
      final blocked = on && _blocked;
      final (glyph, tone, title, body) = !on
          ? (
              DorakGlyph.bell,
              t.colorScheme.onSurfaceVariant,
              'Turn alerts are off',
              "You won't hear when a machine is yours.",
            )
          : blocked
          ? (
              DorakGlyph.alert,
              p.redInk,
              'Notifications are blocked',
              "You'll miss your turn while Dorak is closed.",
            )
          : (
              DorakGlyph.bell,
              p.greenInk,
              'Turn alerts are on',
              "We'll tell you when a machine is yours.",
            );
      return Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            children: [
              Glyph(glyph, color: tone),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: t.textTheme.titleSmall?.copyWith(
                        color: blocked ? p.redInk : null,
                      ),
                    ),
                    Text(
                      body,
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (blocked)
                FilledButton(
                  onPressed: _allow,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('Allow'),
                )
              else
                Switch(
                  value: on,
                  onChanged: (v) {
                    settings.setTurnAlerts(v);
                    if (v) _check();
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Kept small at the bottom: members rarely need it, support sometimes does.
class _IdRow extends StatelessWidget {
  const _IdRow(this.memberId);
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Member ID',
              style: t.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(width: 8),
            Text(_shortId(memberId), style: stamp(16, color: muted)),
            const Spacer(),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: memberId));
                if (context.mounted) showNotice(context, 'Member ID copied');
              },
              child: Semantics(
                label: 'Copy member ID $memberId',
                excludeSemantics: true,
                child: const Text('Copy'),
              ),
            ),
          ],
        ),
        Text(
          'Your name, ID and history are kept on this phone. Reinstalling '
          'Dorak starts them fresh.',
          style: t.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

/// The name editor: a live preview of the plate others will see, then the
/// field. Pops true after a successful save.
class _NameSheet extends StatefulWidget {
  const _NameSheet();

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: context.read<MemberProvider>().identity?.displayName ?? '',
  );
  bool _saving = false;
  String? _failure;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    try {
      MemberIdentityService.validateDisplayName(value ?? '');
      return null;
    } on FormatException {
      return 'Enter a name with 1–40 characters after trimming.';
    }
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    final member = context.read<MemberProvider>();
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await member.saveDisplayName(_name.text);
      if (!mounted) return;
      if (member.status != MemberStatus.ready || member.identity == null) {
        setState(() => _failure = 'Could not load the saved name. Try again.');
        return;
      }
      Navigator.pop(context, true);
    } on FormatException {
      if (mounted) _formKey.currentState?.validate();
    } on Object {
      if (mounted) {
        setState(() => _failure = 'Could not save your name. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Name on your plate', style: t.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Others see it in every line you join.',
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: _name,
              builder: (context, value, _) =>
                  _QueuePreview(name: value.text.trim()),
            ),
            const SizedBox(height: 16),
            Form(
              key: _formKey,
              child: TextFormField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  hintText: 'e.g. Mina A.',
                  helperText: '1–40 characters',
                ),
                validator: _validateName,
                onFieldSubmitted: (_) => _save(),
              ),
            ),
            if (_failure != null) ...[
              const SizedBox(height: 6),
              Semantics(
                liveRegion: true,
                child: Row(
                  children: [
                    Glyph(DorakGlyph.alert, size: 18, color: p.redInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _failure!,
                        style: t.textTheme.bodyMedium?.copyWith(
                          color: p.redInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save display name'),
            ),
          ],
        ),
      ),
    );
  }
}

/// How the name will look in someone else's line, updated as it is typed.
class _QueuePreview extends StatelessWidget {
  const _QueuePreview({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final shown = name.isEmpty ? null : name;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: [
          MemberPlate(initials: _initials(shown), size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              shown ?? 'Your name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.textTheme.titleSmall?.copyWith(
                color: shown == null
                    ? t.colorScheme.onSurfaceVariant
                    : t.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
