import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../settings.dart';
import '../theme.dart';
import 'machine_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _filter = 'All';

  List<Machine> get _visible => machines.where((m) {
        if (_filter == 'All') return true;
        if (_filter == 'Favourites') return settings.favourites.contains(m.id);
        return m.muscleGroup == _filter;
      }).toList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([settings, machinesRevision]),
      builder: (context, _) {
        final visible = _visible;
        return SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                sliver: SliverToBoxAdapter(child: _Header()),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 8),
                    children: [
                      for (final f in ['All', 'Favourites', ...muscleGroups])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f),
                            selected: _filter == f,
                            onSelected: (_) => setState(() => _filter = f),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (visible.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('No machines here yet.')),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 240,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 168,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => MachineCard(machine: visible[i]),
                      childCount: visible.length,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    int count(MachineStatus s) => machines.where((m) => m.status == s).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Dorak',
            style: t.textTheme.headlineMedium?.copyWith(color: brandGreen)),
        const SizedBox(height: 4),
        Text('Know the wait before you walk over.',
            style: t.textTheme.bodyMedium
                ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final s in MachineStatus.values) ...[
              Expanded(child: _CountTile(status: s, count: count(s))),
              if (s != MachineStatus.values.last) const SizedBox(width: 10),
            ],
          ],
        ),
      ],
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({required this.status, required this.count});
  final MachineStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$count',
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()])),
          Text(statusLabel(status),
              style: TextStyle(color: c, fontWeight: FontWeight.w600)),
        ],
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
    final m = machine;
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
            color: statusColor(context, m.status).withValues(alpha: 0.5),
            width: 1.5),
      ),
      child: InkWell(
        onTap: () => openMachine(context, m),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(m.icon, size: 28),
                  const Spacer(),
                  StatusBadge(status: m.status),
                ],
              ),
              const Spacer(),
              Text(m.name,
                  style: t.textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(m.muscleGroup,
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.schedule,
                      size: 16, color: t.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    m.status == MachineStatus.free
                        ? 'No wait'
                        : '~${m.waitMinutes} min',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                  const SizedBox(width: 8),
                  if (m.queue.isNotEmpty)
                    Expanded(
                      child: Text('${m.queue.length} waiting',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.bodySmall?.copyWith(
                              color: t.colorScheme.onSurfaceVariant)),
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

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final MachineStatus status;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: 14, color: c),
          const SizedBox(width: 4),
          Text(statusLabel(status),
              style: TextStyle(
                  color: c, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
