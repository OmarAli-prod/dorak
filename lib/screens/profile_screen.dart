import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../domain/wait_estimator.dart';
import '../main.dart' show standings;
import '../models/machine.dart';
import '../providers/machine_list_provider.dart';
import '../providers/member_provider.dart';
import '../providers/read_status.dart';
import '../services/member_identity_service.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';
import 'format_wait.dart';
import 'machine_detail_screen.dart';

/// The member's own plate: who they are in every queue, where they stand
/// right now, and the name others see on their plate.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.onScan});

  /// Opens the Scan tab from the "not in a line" state.
  final VoidCallback? onScan;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _initialized = false;
  String? _lastLoadedName;
  bool _saving = false;
  String? _feedback;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final member = context.watch<MemberProvider>();
    if (member.status == MemberStatus.ready) {
      final savedName = member.identity?.displayName ?? '';
      if (!_initialized || _name.text == _lastLoadedName) {
        _name.text = savedName;
      }
      _lastLoadedName = savedName;
      _initialized = true;
    }
  }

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
      _feedback = null;
    });
    try {
      await member.saveDisplayName(_name.text);
      if (!mounted) return;
      if (member.status != MemberStatus.ready || member.identity == null) {
        setState(() {
          _failed = true;
          _feedback = 'Could not load the saved name. Try again.';
        });
        return;
      }
      _name.text = member.identity!.displayName ?? '';
      setState(() {
        _failed = false;
        _feedback = 'Display name saved.';
      });
    } on FormatException {
      if (mounted) _formKey.currentState?.validate();
    } on Object {
      if (mounted) {
        setState(() {
          _failed = true;
          _feedback = 'Could not save your name. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
                _Hero(
                  name: identity?.displayName,
                  memberId: identity?.memberId ?? '',
                  lines: lines,
                ),
                if (list != null && identity != null) ...[
                  const SizedBox(height: 28),
                  Text('Your lines', style: t.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  _LinesView(
                    list: list,
                    lines: lines!,
                    memberId: identity.memberId,
                    onScan: widget.onScan,
                  ),
                ],
                const SizedBox(height: 28),
                Text('Name on your plate', style: t.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Others see it in every line you join.',
                  style: t.textTheme.bodyMedium?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder(
                  valueListenable: _name,
                  builder: (context, value, _) =>
                      _QueuePreview(name: value.text.trim()),
                ),
                const SizedBox(height: 14),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _name,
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
                if (_feedback != null) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      children: [
                        Glyph(
                          _failed ? DorakGlyph.alert : DorakGlyph.check,
                          size: 18,
                          color: _failed ? p.redInk : p.greenInk,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _feedback!,
                            style: t.textTheme.bodyMedium?.copyWith(
                              color: _failed ? p.redInk : p.greenInk,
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
            ],
          ),
        ),
      ),
    );
  }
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
  const _Hero({required this.name, required this.memberId, this.lines});
  final String? name;
  final String memberId;
  final _Lines? lines;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final summary = lines?.summary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
        child: Row(
          children: [
            MemberPlate(initials: _initials(name), size: 108),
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
                  const SizedBox(height: 12),
                  _IdChip(memberId),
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
              width: size * 0.78,
              height: size * 0.78,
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
                bottom: size * 0.025,
                child: Text(
                  'YOU',
                  style: stamp(
                    size * 0.095,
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

class _IdChip extends StatelessWidget {
  const _IdChip(this.memberId);
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    return Semantics(
      button: true,
      label: 'Member ID $memberId. Copy',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: memberId));
            if (context.mounted) showNotice(context, 'Member ID copied');
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
              decoration: ShapeDecoration(
                shape: StadiumBorder(
                  side: BorderSide(color: t.colorScheme.outline),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ID',
                    style: archivo(
                      12,
                      FontWeight.w700,
                      width: 80,
                    ).copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _shortId(memberId),
                    style: stamp(17, color: t.colorScheme.onSurface),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Copy',
                    style: archivo(
                      12.5,
                      FontWeight.w700,
                    ).copyWith(color: p.blueInk),
                  ),
                ],
              ),
            ),
          ),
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
      return const Skeleton(child: Bone(height: 92, radius: 20));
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
      children: [
        for (final line in lines.items) ...[
          _LineCard(line: line, memberId: memberId),
          if (line != lines.items.last) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _LineCard extends StatelessWidget {
  const _LineCard({required this.line, required this.memberId});
  final _Line line;
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final m = line.machine;
    final onIt = line.place == 0;
    final wait = formatEstimatedWait(
      estimateWaitSeconds(m, memberId: memberId, now: LiveClock.of(context)),
    );
    return Pressable(
      onTap: () => openMachine(context, m.id),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Glyph(equipmentGlyph(m), size: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.titleMedium,
                        ),
                        Text(
                          onIt ? "It's yours now" : 'Your turn in $wait',
                          style: t.textTheme.bodySmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    onIt ? 'ON IT' : '#${line.place}',
                    style: stamp(onIt ? 26 : 34, color: p.blueInk),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PlateSleeve(machine: m, memberId: memberId),
            ],
          ),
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
          const SizedBox(width: 12),
          Text('#2', style: stamp(22, color: p.blueInk)),
        ],
      ),
    );
  }
}
