import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/wait_estimator.dart';
import '../main.dart' show Logo, standings;
import '../providers/member_provider.dart';
import '../models/machine.dart';
import '../providers/machine_list_provider.dart';
import '../providers/read_status.dart';
import '../settings.dart';
import '../theme.dart';
import '../ui/glyphs.dart';
import '../ui/kit.dart';
import 'format_wait.dart';
import 'machine_detail_screen.dart';

export '../ui/kit.dart' show StatusBadge;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.onScan});

  /// Switches to the Scan tab; used by empty states.
  final VoidCallback? onScan;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _filter = 'All';
  MachineStatus? _status;
  bool _byWait = false;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Lowercase letters and digits only, so "drk5", "DRK-05" and "05" match.
  static String _norm(String v) =>
      v.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  bool _matches(Machine m) {
    final q = _norm(_query);
    if (q.isEmpty) return true;
    final digits = RegExp(r'^\d+$').hasMatch(q);
    final code = _norm(m.id);
    if (digits) return code.endsWith(q.padLeft(2, '0')) || code.contains(q);
    return _norm(m.name).contains(q) ||
        _norm(m.muscleGroup).contains(q) ||
        code.contains(q);
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  /// Example search drawn from this gym's own machines.
  static String _searchHint(List<Machine> all) {
    final m = all.isEmpty ? null : all.first;
    return m == null
        ? 'Search by machine name or code.'
        : 'Try a name like ${m.name.split(' ').first} or a code like ${m.id}.';
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<MachineListProvider>(
      builder: (context, provider, _) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final all = provider.machines;
          final groups = all.map((m) => m.muscleGroup).toSet().toList()..sort();
          final filters = ['All', 'Favourites', ...groups];
          final active = filters.contains(_filter) ? _filter : 'All';
          final visible = all.where((m) {
            if (!_matches(m)) return false;
            if (_status != null && m.status != _status) return false;
            if (active == 'All') return true;
            if (active == 'Favourites') {
              return settings.favourites.contains(m.id);
            }
            return m.muscleGroup == active;
          }).toList();
          if (_byWait) {
            // Shortest wait first, so the quickest machine is the first card.
            final now = LiveClock.of(context);
            final wait = {
              for (final m in visible) m.id: estimateWaitSeconds(m, now: now),
            };
            // Broken machines sink to the end.
            int rank(Machine m) => m.outOfOrder ? 1 : 0;
            visible.sort(
              (a, b) => rank(a) != rank(b)
                  ? rank(a).compareTo(rank(b))
                  : wait[a.id]!.compareTo(wait[b.id]!) != 0
                  ? wait[a.id]!.compareTo(wait[b.id]!)
                  : a.name.compareTo(b.name),
            );
          }
          final loading = provider.status == ReadStatus.loading;
          final scale = MediaQuery.textScalerOf(context).scale(1);

          return SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _Header(
                      machines: all,
                      loading: loading,
                      showCounts: provider.status == ReadStatus.ready,
                      selected: _status,
                      onSelect: (s) =>
                          setState(() => _status = _status == s ? null : s),
                    ),
                  ),
                ),
                if (provider.status == ReadStatus.ready)
                  SliverToBoxAdapter(child: _YourLines(machines: all)),
                if (provider.status == ReadStatus.ready)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    sliver: SliverToBoxAdapter(
                      child: _SearchField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v),
                        onClear: _clearSearch,
                      ),
                    ),
                  ),
                if (provider.status == ReadStatus.ready)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 64,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              avatar: const Glyph(DorakGlyph.clock, size: 18),
                              label: const Text('Shortest wait'),
                              selected: _byWait,
                              showCheckmark: false,
                              onSelected: (v) => setState(() => _byWait = v),
                            ),
                          ),
                          for (final f in filters)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(f),
                                selected: active == f,
                                onSelected: (_) => setState(() => _filter = f),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (loading)
                  _grid(scale, [
                    for (var i = 0; i < 6; i++) const _CardSkeleton(),
                  ])
                else if (provider.status == ReadStatus.error)
                  SliverToBoxAdapter(
                    child: FeedbackView(
                      glyph: DorakGlyph.alert,
                      tone: Plates.of(context).redInk,
                      title: 'Could not load machines.',
                      message:
                          'Check your connection. The list updates live '
                          'as soon as you are back online.',
                      action: FilledButton.icon(
                        onPressed: provider.retry,
                        icon: const Glyph(DorakGlyph.refresh, size: 20),
                        label: const Text('Retry'),
                      ),
                    ),
                  )
                else if (provider.status == ReadStatus.empty)
                  const SliverToBoxAdapter(
                    child: FeedbackView(
                      glyph: DorakGlyph.plate,
                      title: 'No machines available yet.',
                      message:
                          'Your gym has not added machines to Dorak. '
                          'Ask the front desk to set them up.',
                    ),
                  )
                else if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: _query.trim().isNotEmpty
                        ? FeedbackView(
                            glyph: DorakGlyph.magnifier,
                            title: 'No machine matches "${_query.trim()}"',
                            message: _searchHint(all),
                            action: TextButton(
                              onPressed: () {
                                _clearSearch();
                                setState(() {
                                  _filter = 'All';
                                  _status = null;
                                });
                              },
                              child: const Text('Clear search'),
                            ),
                          )
                        : active == 'Favourites' && _status == null
                        ? FeedbackView(
                            glyph: DorakGlyph.starHollow,
                            title: 'No favourites yet',
                            message:
                                'Open a machine and tap its star to pin it '
                                'here.',
                            action: widget.onScan == null
                                ? null
                                : OutlinedButton.icon(
                                    onPressed: widget.onScan,
                                    icon: const Glyph(
                                      DorakGlyph.scanFrame,
                                      size: 20,
                                    ),
                                    label: const Text('Scan a machine'),
                                  ),
                          )
                        : FeedbackView(
                            glyph: DorakGlyph.grid,
                            title: 'No machines match this filter.',
                            message: _status == null
                                ? null
                                : 'Nothing is "${statusLabel(_status!)}" in '
                                      '$active right now.',
                            action: TextButton(
                              onPressed: () => setState(() {
                                _filter = 'All';
                                _status = null;
                              }),
                              child: const Text('Show all machines'),
                            ),
                          ),
                  )
                else
                  _grid(scale, [
                    for (final m in visible) MachineCard(machine: m),
                  ]),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Rows of cards that size to their content, equal height per row, so
  /// large system fonts never clip and short content leaves no dead gap.
  Widget _grid(double scale, List<Widget> children) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
    sliver: SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = (constraints.crossAxisExtent / 260).ceil().clamp(2, 4);
        final rows = (children.length / columns).ceil();
        return SliverList.separated(
          itemCount: rows,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, r) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: 12),
                  Expanded(
                    child: r * columns + c < children.length
                        ? children[r * columns + c]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.machines,
    required this.loading,
    required this.showCounts,
    required this.selected,
    required this.onSelect,
  });
  final List<Machine> machines;
  final bool loading;
  final bool showCounts;
  final MachineStatus? selected;
  final ValueChanged<MachineStatus> onSelect;

  static const _tiles = [
    MachineStatus.free,
    MachineStatus.busy,
    MachineStatus.queued,
  ];

  /// One live line: how many are free, or the shortest wait when none are.
  String _summary(BuildContext context) {
    if (!showCounts || machines.isEmpty) {
      return 'Know the wait before you walk over.';
    }
    final free = machines.where((m) => m.status == MachineStatus.free).length;
    if (free > 0) {
      return free == 1
          ? '1 machine free right now'
          : '$free machines free right now';
    }
    final usable = machines.where((m) => !m.outOfOrder);
    if (usable.isEmpty) return 'Every machine is out of order.';
    final shortest = usable
        .map((m) => estimateWaitSeconds(m, now: LiveClock.of(context)))
        .reduce((a, b) => a < b ? a : b);
    return 'All in use. Shortest wait ${WaitStamp.label(shortest)}.';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    int count(MachineStatus s) => machines.where((m) => m.status == s).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Logo(size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Dorak', style: theme.textTheme.headlineMedium),
                  AnimatedSwitcher(
                    duration: motion(context, 200),
                    child: Text(
                      _summary(context),
                      key: ValueKey(_summary(context)),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (showCounts || loading) const SizedBox(height: 18),
        if (showCounts || loading)
          Row(
            children: [
              // Broken machines get no tile: their cards say so, greyed.
              for (final s in _tiles) ...[
                Expanded(
                  child: loading
                      ? const Skeleton(child: Bone(height: 96, radius: 20))
                      : _CountTile(
                          status: s,
                          count: count(s),
                          selected: selected == s,
                          onTap: () => onSelect(s),
                        ),
                ),
                if (s != _tiles.last) const SizedBox(width: 10),
              ],
            ],
          ),
      ],
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.status,
    required this.count,
    required this.selected,
    required this.onTap,
  });
  final MachineStatus status;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = Plates.of(context).status(status);
    final label = statusLabel(status);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '$count $label. ${selected ? 'Showing only these' : 'Show only these'}',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Material(
          color: t.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: selected
                  ? t.colorScheme.onSurface
                  : Plates.of(context).hairline,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.fill,
                          shape: BoxShape.circle,
                        ),
                        child: Glyph(
                          statusGlyph(status),
                          size: 15,
                          color: c.on,
                        ),
                      ),
                      const Spacer(),
                      Roll(
                        id: count,
                        value: count,
                        child: Text('$count', style: stamp(40)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.labelLarge?.copyWith(fontSize: 14),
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

class MachineCard extends StatelessWidget {
  const MachineCard({super.key, required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = Plates.of(context);
    final c = p.status(machine.status);
    final free = machine.status == MachineStatus.free;
    final favourite = settings.favourites.contains(machine.id);
    final wait = estimateWaitSeconds(machine, now: LiveClock.of(context));
    final waiting = machine.waiting.length;
    // One read for screen readers: the card shows state by color, plates
    // and pill, so say it in words.
    final label = [
      machine.name,
      if (favourite) 'favourite',
      statusLabel(machine.status),
      if (waiting > 0) '$waiting waiting',
      if (!machine.outOfOrder) WaitStamp.label(wait),
    ].join(', ');
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: () => openMachine(context, machine.id),
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: free
                ? const BorderSide(color: brandGreen, width: 2)
                : BorderSide(color: p.hairline),
          ),
          child: InkWell(
            onTap: () => openMachine(context, machine.id),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: the equipment on a plate in its state color,
                  // and the state in words opposite it.
                  Row(
                    children: [
                      AnimatedContainer(
                        duration: motion(context, 240),
                        curve: easeOut,
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.fill,
                          shape: BoxShape.circle,
                        ),
                        child: Glyph(
                          equipmentGlyph(machine),
                          size: 23,
                          color: c.on,
                        ),
                      ),
                      const Spacer(),
                      if (favourite) ...[
                        Glyph(DorakGlyph.star, size: 16, color: p.yellowInk),
                        const SizedBox(width: 6),
                      ],
                      StatusBadge(status: machine.status),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    machine.name,
                    style: t.textTheme.titleMedium?.copyWith(fontSize: 17),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    machine.muscleGroup,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Spacer(),
                  // The one number the card is for; a broken machine has none.
                  machine.outOfOrder
                      ? Text('—', style: stamp(30, color: c.ink))
                      : WaitStamp(seconds: wait, size: 30),
                  const SizedBox(height: 8),
                  PlateSleeve(machine: machine, maxPlates: 6),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Always-visible search; filters instantly as you type.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final pill = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide(color: Plates.of(context).hairline),
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        onTapOutside: (_) => FocusScope.of(context).unfocus(),
        decoration: InputDecoration(
          hintText: 'Search machines or codes',
          fillColor: t.colorScheme.surfaceContainerLow,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: pill,
          enabledBorder: pill,
          focusedBorder: pill.copyWith(
            borderSide: BorderSide(color: t.colorScheme.onSurface, width: 2),
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Glyph(
              DorakGlyph.magnifier,
              size: 20,
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minHeight: 48),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: onClear,
                  icon: const Glyph(DorakGlyph.close, size: 18),
                ),
        ),
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();
  @override
  Widget build(BuildContext context) => Skeleton(
    child: Card(
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Bone(width: 46, height: 46, radius: 99),
                Spacer(),
                Bone(width: 54, height: 22, radius: 99),
              ],
            ),
            SizedBox(height: 14),
            Bone(width: 110, height: 16),
            SizedBox(height: 6),
            Bone(width: 70, height: 12),
            SizedBox(height: 44),
            Bone(width: 80, height: 26),
            SizedBox(height: 10),
            Bone(height: 10, radius: 99),
          ],
        ),
      ),
    ),
  );
}

/// The member's own lines, pinned above the grid: where they stand without
/// hunting for the card. Hidden when they are in no line.
class _YourLines extends StatelessWidget {
  const _YourLines({required this.machines});
  final List<Machine> machines;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<MemberProvider?>()?.identity?.memberId;
    if (me == null) return const SizedBox.shrink();
    final at = standings(machines, me);
    final mine = [
      for (final m in machines)
        if (at[m.id] case final place?) (machine: m, place: place),
    ]..sort((a, b) => a.place.compareTo(b.place));
    if (mine.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    final p = Plates.of(context);
    final now = LiveClock.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        children: [
          for (final (:machine, :place) in mine) ...[
            Builder(
              builder: (context) {
                final onIt = place == 0;
                final left = onIt
                    ? Duration(seconds: machine.turnDurationSeconds) -
                          now.difference(machine.occupant!.startedAt)
                    : Duration.zero;
                final over = onIt && left <= Duration.zero;
                final detail = !onIt
                    ? formatEstimatedWait(
                        estimateWaitSeconds(machine, memberId: me, now: now),
                      )
                    : over
                    ? (machine.waiting.isEmpty
                          ? 'Time is up'
                          : 'Time is up · ${machine.waiting.length} waiting')
                    : '${(left.inSeconds + 59) ~/ 60} min left';
                return Material(
                  color: p.blue.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => openMachine(context, machine.id),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.blue,
                              shape: BoxShape.circle,
                            ),
                            child: onIt
                                ? Glyph(
                                    equipmentGlyph(machine),
                                    size: 20,
                                    color: p.onBlue,
                                  )
                                : Text(
                                    '$place',
                                    style: stamp(20, color: p.onBlue),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: onIt
                                        ? 'On ${machine.name}'
                                        : '#$place for ${machine.name}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' · $detail',
                                    style: TextStyle(
                                      color: over && machine.waiting.isNotEmpty
                                          ? p.redInk
                                          : t.colorScheme.onSurfaceVariant,
                                      fontWeight: over ? FontWeight.w700 : null,
                                    ),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.bodyMedium,
                            ),
                          ),
                          Transform.flip(
                            flipX: true,
                            child: Glyph(
                              DorakGlyph.arrowLeft,
                              size: 18,
                              color: p.blueInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (machine != mine.last.machine) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
