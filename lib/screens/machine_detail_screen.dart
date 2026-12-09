import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../domain/claim_turn.dart';
import '../domain/wait_estimator.dart';
import '../models/machine.dart';
import '../providers/machine_detail_provider.dart';
import '../providers/member_provider.dart';
import '../providers/read_status.dart';
import '../repositories/machine_repository.dart';
import '../repositories/queue_repository.dart';
import '../services/activity_log.dart';
import '../services/member_identity_service.dart';
import '../services/push_service.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';
import 'format_wait.dart';

Future<void> openMachine(BuildContext context, String machineId) {
  settings.rememberMachine(machineId);
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => MachineDetailScreen(machineId: machineId),
    ),
  );
}

/// Live subscription + commands for one machine, for any subtree.
class MachineScope extends StatelessWidget {
  const MachineScope({super.key, required this.machineId, required this.child});
  final String machineId;
  final Widget child;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => MachineDetailProvider(
      context.read<MachineRepository>(),
      context.read<QueueRepository>(),
      machineId,
    ),
    child: child,
  );
}

class MachineDetailScreen extends StatelessWidget {
  const MachineDetailScreen({super.key, required this.machineId});
  final String machineId;

  @override
  Widget build(BuildContext context) =>
      MachineScope(machineId: machineId, child: const _MachineDetailView());
}

class _MachineDetailView extends StatelessWidget {
  const _MachineDetailView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MachineDetailProvider>();
    final member = context.watch<MemberProvider>();
    final machine = provider.machine;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final me = member.identity?.memberId;
    return Scaffold(
      appBar: AppBar(
        actions: machine == null
            ? null
            : [
                if (!machine.outOfOrder) const _ReportButton(),
                _FavouriteButton(id: machine.id),
              ],
      ),
      body: AnimatedSwitcher(
        duration: motion(context, 220),
        child: switch (provider.status) {
          ReadStatus.loading => const _DetailSkeleton(),
          ReadStatus.empty => _ReadFeedback(
            title: 'Machine not found.',
            message:
                'Code ${provider.machineId} is not set up at this gym. '
                'It may have been removed.',
            retry: provider.retry,
          ),
          ReadStatus.error => _ReadFeedback(
            title: 'Could not load this machine.',
            message: 'Check your connection and try again.',
            retry: provider.retry,
          ),
          ReadStatus.ready => SafeArea(
            bottom: false,
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(24, 4, 12, 24),
                          children: [
                            _Hero(machine: machine!),
                            const SizedBox(height: 20),
                            _NowPanel(machine: machine, memberId: me),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 4, 24, 24),
                          children: [
                            _QueueList(machine: machine, memberId: me),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      _Hero(machine: machine!),
                      const SizedBox(height: 20),
                      _NowPanel(machine: machine, memberId: me),
                      const SizedBox(height: 28),
                      _QueueList(machine: machine, memberId: me),
                    ],
                  ),
          ),
        },
      ),
      bottomNavigationBar:
          provider.status != ReadStatus.ready || machine == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                border: Border(
                  top: BorderSide(color: Plates.of(context).hairline),
                ),
              ),
              child: SafeArea(
                minimum: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: const MachineActions(),
              ),
            ),
    );
  }
}

/// Flags a broken machine so nobody joins a line for it.
class _ReportButton extends StatelessWidget {
  const _ReportButton();

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Report out of order',
    icon: const Glyph(DorakGlyph.alert),
    onPressed: () async {
      final provider = context.read<MachineDetailProvider>();
      final name = provider.machine?.name ?? 'this machine';
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Report $name out of order?'),
          content: const Text(
            'Nobody can join until someone marks it working again. People '
            'already in line keep their places.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Report'),
            ),
          ],
        ),
      );
      if (sure != true || !context.mounted) return;
      final ok = await provider.setOutOfOrder(true);
      if (!context.mounted) return;
      showNotice(
        context,
        ok
            ? 'Reported. Thanks for the heads-up.'
            : provider.commandMessage ?? 'Could not report. Try again.',
        error: !ok,
      );
    },
  );
}

class _FavouriteButton extends StatelessWidget {
  const _FavouriteButton({required this.id});
  final String id;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) {
      final on = settings.favourites.contains(id);
      return IconButton(
        tooltip: on ? 'Remove from favourites' : 'Add to favourites',
        isSelected: on,
        // The star pops in when pinned; unpinning just swaps back.
        icon: AnimatedSwitcher(
          duration: motion(context, on ? 300 : 120),
          transitionBuilder: (child, a) => ScaleTransition(
            scale: Tween(
              begin: 0.6,
              end: 1.0,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: Glyph(
            on ? DorakGlyph.star : DorakGlyph.starHollow,
            key: ValueKey(on),
            color: on
                ? Plates.of(context).yellowInk
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
        onPressed: () {
          if (settings.vibrate) HapticFeedback.selectionClick();
          settings.toggleFavourite(id);
        },
      );
    },
  );
}

/// The primary action for the current member on the scoped machine.
/// Used by the detail screen's bottom bar and the scan preview sheet.
class MachineActions extends StatelessWidget {
  const MachineActions({super.key, this.onDone});

  /// Called after a successful command, e.g. to close a sheet.
  final VoidCallback? onDone;

  Future<void> _run(
    BuildContext context,
    MachineDetailProvider provider,
    Future<bool> Function() action,
    String Function(Machine? after) success,
  ) async {
    final ok = await action();
    if (!context.mounted) return;
    if (settings.vibrate) {
      ok ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact();
    }
    final message = ok ? success(provider.machine) : provider.commandMessage;
    if (message != null) showNotice(context, message, error: !ok);
    if (ok) onDone?.call();
  }

  String _joined(Machine? m, String me) {
    if (m == null) return 'Joined.';
    if (m.occupant?.memberId == me) {
      return "It's yours. Tap I'm done when you finish.";
    }
    final i = m.waiting.indexWhere((e) => e.memberId == me);
    return i < 0 ? 'Joined.' : "You're #${i + 1} in line.";
  }

  Future<void> _join(
    BuildContext context,
    MachineDetailProvider detail,
    MemberProvider member,
  ) async {
    final identity = member.identity;
    if (identity == null) return;
    if (identity.displayName == null) {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => ChangeNotifierProvider.value(
          value: member,
          child: const _NameDialog(),
        ),
      );
      if (saved != true || !context.mounted || member.identity == null) return;
    }
    final me = member.identity!;
    await _run(
      context,
      detail,
      () => detail.join(me),
      (m) => _joined(m, me.memberId),
    );
    // Waiting is when a closed-app alert matters: ask for notifications now.
    final waiting = detail.machine?.waiting ?? const [];
    if (waiting.any((e) => e.memberId == me.memberId)) {
      await push?.askPermission();
    }
  }

  Future<void> _leave(
    BuildContext context,
    MachineDetailProvider provider,
    String memberId,
    String entryId,
    int position,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave the queue?'),
        content: Text(
          "You'll lose your place (#$position). Joining again puts you at the "
          'back.',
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
            child: const Text('Leave queue'),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    await _run(
      context,
      provider,
      () => provider.leave(memberId, entryId),
      (_) => 'You left the queue.',
    );
  }

  /// Which of the action layouts is showing; a change crossfades.
  static String _layout(MachineDetailProvider d, MemberProvider m) {
    final machine = d.machine;
    final me = m.identity?.memberId;
    if (machine == null || m.status == MemberStatus.loading) return 'load';
    if (m.status == MemberStatus.error || me == null) return 'error';
    if (machine.occupant?.memberId == me) {
      return machine.occupant!.claimed ? 'on-it' : 'claim';
    }
    if (machine.waiting.any((e) => e.memberId == me)) return 'waiting';
    return machine.outOfOrder ? 'out' : 'join';
  }

  @override
  Widget build(BuildContext context) {
    final layout = _layout(
      context.watch<MachineDetailProvider>(),
      context.watch<MemberProvider>(),
    );
    return AnimatedSize(
      duration: motion(context, 220),
      curve: easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: motion(context, 220),
        switchInCurve: easeOut,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(layout), child: _content(context)),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final provider = context.watch<MachineDetailProvider>();
    final member = context.watch<MemberProvider>();
    final machine = provider.machine;
    final t = Theme.of(context);
    final p = Plates.of(context);
    if (machine == null || member.status == MemberStatus.loading) {
      return const Skeleton(child: Bone(height: 56, radius: 99));
    }
    if (member.status == MemberStatus.error || member.identity == null) {
      return OutlinedButton.icon(
        onPressed: member.load,
        icon: const Glyph(DorakGlyph.refresh, size: 20),
        label: const Text('Retry member profile'),
      );
    }
    final identity = member.identity!;
    final pending = provider.commandStatus == CommandStatus.pending;
    Widget busy(String label) => Row(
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
        Text(label),
      ],
    );

    final now = LiveClock.of(context);
    final occupant = machine.occupant;
    if (occupant != null &&
        occupant.memberId == identity.memberId &&
        !occupant.claimed) {
      final left = claimWindow - now.difference(occupant.startedAt);
      final next = machine.waiting.isEmpty ? null : machine.waiting.first;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              left > Duration.zero
                  ? "It's your turn. Claim it within "
                        '${(left.inSeconds + 59) ~/ 60} min.'
                  : "It's your turn. Claim it now; "
                        '${next == null ? 'it is still yours' : 'the next person can take it'}.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium?.copyWith(
                color: p.blueInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _wide(
            FilledButton.icon(
              icon: pending ? null : const Glyph(DorakGlyph.check, size: 22),
              label: pending ? busy('Claiming…') : const Text("I'm here"),
              onPressed: pending
                  ? null
                  : () => _run(
                      context,
                      provider,
                      () => provider.claim(identity.memberId, occupant.turnId),
                      (_) =>
                          'Your ${(machine.turnDurationSeconds + 59) ~/ 60} '
                          'min starts now.',
                    ),
            ),
          ),
          TextButton(
            onPressed: pending
                ? null
                : () => _run(
                    context,
                    provider,
                    () => provider.done(identity.memberId, occupant.turnId),
                    (_) => next == null
                        ? 'Turn passed. The machine is free.'
                        : 'Turn passed to ${next.displayName}.',
                  ),
            child: const Text('Pass my turn'),
          ),
        ],
      );
    }
    if (machine.occupant?.memberId == identity.memberId) {
      final next = machine.waiting.isEmpty ? null : machine.waiting.first;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TurnClock(machine: machine),
          const SizedBox(height: 10),
          _wide(
            FilledButton.icon(
              icon: pending ? null : const Glyph(DorakGlyph.check, size: 22),
              label: pending ? busy('Finishing…') : const Text("I'm done"),
              onPressed: pending
                  ? null
                  : () => _run(
                      context,
                      provider,
                      () async {
                        final turn = machine.occupant!;
                        final ok = await provider.done(
                          identity.memberId,
                          turn.turnId,
                        );
                        if (ok) {
                          activity.record(
                            machineId: machine.id,
                            machineName: machine.name,
                            start: turn.startedAt,
                            end: DateTime.now(),
                          );
                        }
                        return ok;
                      },
                      (_) => next == null
                          ? 'Turn finished. The machine is free.'
                          : 'Turn finished. ${next.displayName} is up.',
                    ),
            ),
          ),
        ],
      );
    }
    final position = machine.waiting.indexWhere(
      (e) => e.memberId == identity.memberId,
    );
    if (position >= 0) {
      final row = Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.blue, shape: BoxShape.circle),
            child: Text('${position + 1}', style: stamp(24, color: p.onBlue)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'You are #${position + 1} · ${formatEstimatedWait(estimateWaitSeconds(machine, memberId: identity.memberId, now: LiveClock.of(context)))}',
              style: t.textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: pending
                ? null
                : () => _leave(
                    context,
                    provider,
                    identity.memberId,
                    machine.waiting[position].entryId,
                    position + 1,
                  ),
            child: pending ? busy('Leaving…') : const Text('Leave'),
          ),
        ],
      );
      // Next in line behind an unclaimed turn: wait out the window, then
      // the turn may be taken.
      if (position != 0 || occupant == null || occupant.claimed) return row;
      final overdue = now.difference(occupant.startedAt) >= claimWindow;
      final entry = machine.waiting.first;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          const SizedBox(height: 12),
          if (overdue)
            _wide(
              FilledButton.icon(
                icon: pending ? null : const Glyph(DorakGlyph.play, size: 22),
                label: pending
                    ? busy('Taking turn…')
                    : Text(
                        "Take the turn · ${occupant.displayName} didn't show",
                      ),
                onPressed: pending
                    ? null
                    : () => _run(
                        context,
                        provider,
                        () => provider.skip(
                          identity.memberId,
                          entry.entryId,
                          occupant.turnId,
                        ),
                        (_) => "It's yours. Tap I'm done when you finish.",
                      ),
              ),
            )
          else
            Text(
              '${occupant.displayName} has '
              '${((claimWindow - now.difference(occupant.startedAt)).inSeconds + 59) ~/ 60}'
              ' min to claim the turn. Then you can take it.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      );
    }
    if (machine.outOfOrder) {
      return Row(
        children: [
          Glyph(DorakGlyph.close, color: p.status(machine.status).ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Reported out of order. Joining is paused.',
              style: t.textTheme.titleSmall,
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: pending
                ? null
                : () => _run(
                    context,
                    provider,
                    () => provider.setOutOfOrder(false),
                    (_) => 'Marked as working. People can join again.',
                  ),
            child: pending ? busy('Saving…') : const Text('It works'),
          ),
        ],
      );
    }
    final free = machine.status == MachineStatus.free;
    return _wide(
      FilledButton.icon(
        icon: pending
            ? null
            : Glyph(
                identity.displayName == null
                    ? DorakGlyph.person
                    : free
                    ? DorakGlyph.play
                    : DorakGlyph.personPlus,
                size: 22,
              ),
        label: pending
            ? busy(free ? 'Starting…' : 'Joining…')
            : Text(
                identity.displayName == null
                    ? 'Set name to join'
                    : free
                    ? 'Start now'
                    : 'Join queue · ${formatEstimatedWait(estimateWaitSeconds(machine, now: LiveClock.of(context)))}',
              ),
        onPressed: pending ? null : () => _join(context, provider, member),
      ),
    );
  }

  static Widget _wide(Widget button) => Pressable(
    onTap: null,
    child: SizedBox(width: double.infinity, child: button),
  );
}

/// How long is left of the member's own turn. Once the slot is used up and
/// someone is waiting, it says so plainly: the fair-play nudge.
class _TurnClock extends StatelessWidget {
  const _TurnClock({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final turn = Duration(seconds: machine.turnDurationSeconds);
    final used = LiveClock.of(context).difference(machine.occupant!.startedAt);
    final left = turn - used;
    final waiting = machine.waiting.length;
    final over = left <= Duration.zero;
    final slot = '${(turn.inSeconds + 59) ~/ 60} min';
    final (text, color) = !over
        ? (
            '${(left.inSeconds + 59) ~/ 60} min left in your turn',
            t.colorScheme.onSurfaceVariant,
          )
        : waiting == 0
        ? (
            "Your $slot is up. No one's waiting.",
            t.colorScheme.onSurfaceVariant,
          )
        : ('Your $slot is up · $waiting waiting', p.redInk);
    return Semantics(
      liveRegion: over && waiting > 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Glyph(
            over && waiting > 0 ? DorakGlyph.alert : DorakGlyph.clock,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: t.textTheme.bodyMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadFeedback extends StatelessWidget {
  const _ReadFeedback({
    required this.title,
    required this.message,
    required this.retry,
  });
  final String title;
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => FeedbackView(
    glyph: DorakGlyph.alert,
    tone: Plates.of(context).redInk,
    title: title,
    message: message,
    action: FilledButton.icon(
      onPressed: retry,
      icon: const Glyph(DorakGlyph.refresh, size: 20),
      label: const Text('Retry'),
    ),
    secondary: TextButton(
      onPressed: () => Navigator.maybePop(context),
      child: const Text('Back'),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = Plates.of(context).status(machine.status);
    return Row(
      children: [
        AnimatedContainer(
          duration: motion(context, 240),
          curve: easeOut,
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
          child: Glyph(equipmentGlyph(machine), size: 34, color: c.on),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(machine.name, style: t.textTheme.headlineSmall),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge(status: machine.status),
                  CodeStamp(machine.id),
                  Text(
                    machine.muscleGroup,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NowPanel extends StatelessWidget {
  const _NowPanel({required this.machine, required this.memberId});
  final Machine machine;
  final String? memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final muted = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final occupant = machine.occupant;
    final turnMin = (machine.turnDurationSeconds + 59) ~/ 60;
    final waiting =
        memberId != null && machine.waiting.any((e) => e.memberId == memberId);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        waiting ? 'Your wait' : 'Estimated wait',
                        style: muted,
                      ),
                      const SizedBox(height: 4),
                      WaitStamp(
                        seconds: estimateWaitSeconds(
                          machine,
                          memberId: waiting ? memberId : null,
                          now: LiveClock.of(context),
                        ),
                        size: 52,
                        color: waiting ? Plates.of(context).blueInk : null,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Per turn', style: muted),
                    const SizedBox(height: 4),
                    Text('$turnMin MIN', style: stamp(24)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            PlateSleeve(
              machine: machine,
              memberId: memberId,
              large: true,
              maxPlates: 8,
            ),
            const SizedBox(height: 14),
            Text(
              occupant == null
                  ? 'Nobody on it. Start now and it is yours.'
                  : occupant.memberId == memberId
                  ? "You're on it."
                  : 'In use by ${occupant.displayName}',
              style: t.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Counts full turns; time already spent on the current turn '
              'is not subtracted.',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.machine, required this.memberId});
  final Machine machine;
  final String? memberId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final occupant = machine.occupant;
    Widget disc(Color fill, Widget child) => Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Queue', style: t.textTheme.titleLarge),
            const SizedBox(width: 10),
            Text(
              '${machine.waiting.length}',
              style: stamp(26, color: p.redInk),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (occupant != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: disc(
              occupant.memberId == memberId ? p.blue : p.yellow,
              Glyph(
                DorakGlyph.play,
                size: 18,
                color: occupant.memberId == memberId ? p.onBlue : p.onYellow,
              ),
            ),
            title: Text(
              occupant.memberId == memberId ? 'You' : occupant.displayName,
            ),
            subtitle: const Text('On it now'),
          ),
        if (machine.waiting.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              occupant == null
                  ? 'No one waiting.'
                  : "No one waiting. Join and you're next.",
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (var i = 0; i < machine.waiting.length; i++)
          Builder(
            builder: (context) {
              final e = machine.waiting[i];
              final you = e.memberId == memberId;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: disc(
                  you ? p.blue : p.red.withValues(alpha: 0.14),
                  Text(
                    '${i + 1}',
                    style: stamp(22, color: you ? p.onBlue : p.redInk),
                  ),
                ),
                title: Text(
                  you ? 'You' : e.displayName,
                  style: you
                      ? t.listTileTheme.titleTextStyle?.copyWith(
                          fontWeight: FontWeight.w800,
                        )
                      : null,
                ),
                trailing: Text(
                  formatEstimatedWait(
                    estimateWaitSeconds(
                      machine,
                      memberId: e.memberId,
                      now: LiveClock.of(context),
                    ),
                  ),
                  style: archivo(15, FontWeight.w700, tabular: true),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();
  @override
  Widget build(BuildContext context) => const Skeleton(
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Bone(width: 68, height: 68, radius: 99),
              SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Bone(width: 160, height: 22),
                  SizedBox(height: 10),
                  Bone(width: 120, height: 18, radius: 99),
                ],
              ),
            ],
          ),
          SizedBox(height: 20),
          Bone(height: 230, radius: 20),
          SizedBox(height: 28),
          Bone(width: 100, height: 20),
          SizedBox(height: 16),
          Bone(height: 44),
          SizedBox(height: 12),
          Bone(height: 44),
        ],
      ),
    ),
  );
}

/// Asks for the queue name inline; saves it and pops `true` on success.
class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      MemberIdentityService.validateDisplayName(_controller.text);
    } on FormatException {
      setState(() => _error = 'Enter a name with 1–40 characters.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<MemberProvider>().saveDisplayName(_controller.text);
      if (mounted) Navigator.pop(context, true);
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save your name. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your name in the queue'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Others see this name when you are on a machine or waiting.',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 40,
          enabled: !_saving,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            labelText: 'Display name',
            errorText: _error,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Save and join'),
      ),
    ],
  );
}
