import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/wait_estimator.dart';
import '../models/machine.dart';
import '../providers/machine_list_provider.dart';
import '../providers/read_status.dart';
import '../settings.dart';
import '../theme.dart';
import 'format_wait.dart';
import 'machine_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    return Consumer<MachineListProvider>(
      builder: (context, provider, _) => ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final all = provider.machines;
          final groups =
              all.map((machine) => machine.muscleGroup).toSet().toList()
                ..sort();
          final filters = ['All', 'Favourites', ...groups];
          final activeFilter = filters.contains(_filter) ? _filter : 'All';
          final visible = all.where((machine) {
            if (activeFilter == 'All') return true;
            if (activeFilter == 'Favourites') {
              return settings.favourites.contains(machine.id);
            }
            return machine.muscleGroup == activeFilter;
          }).toList();
          return SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: _Header(
                      machines: all,
                      showCounts:
                          provider.status == ReadStatus.ready ||
                          provider.status == ReadStatus.empty,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 56,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      children: [
                        for (final filter in filters)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(filter),
                              selected: activeFilter == filter,
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (provider.status == ReadStatus.loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (provider.status == ReadStatus.error)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _ReadFeedback(
                      message: 'Could not load machines.',
                      retry: provider.retry,
                    ),
                  )
                else if (provider.status == ReadStatus.empty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: Text('No machines available yet.')),
                  )
                else if (visible.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Text('No machines match this filter.'),
                    ),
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
                        (context, index) =>
                            MachineCard(machine: visible[index]),
                        childCount: visible.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReadFeedback extends StatelessWidget {
  const _ReadFeedback({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: retry, child: const Text('Retry')),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.machines, required this.showCounts});
  final List<Machine> machines;
  final bool showCounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    int count(MachineStatus status) =>
        machines.where((machine) => machine.status == status).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dorak',
          style: theme.textTheme.headlineMedium?.copyWith(color: brandGreen),
        ),
        const SizedBox(height: 4),
        Text(
          'Know the wait before you walk over.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (showCounts) const SizedBox(height: 16),
        if (showCounts)
          Row(
            children: [
              for (final status in MachineStatus.values) ...[
                Expanded(
                  child: _CountTile(status: status, count: count(status)),
                ),
                if (status != MachineStatus.values.last)
                  const SizedBox(width: 10),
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
    final color = statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            statusLabel(status),
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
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
    final theme = Theme.of(context);
    final color = statusColor(context, machine.status);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
      ),
      child: InkWell(
        onTap: () => openMachine(context, machine.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.fitness_center, size: 28),
                  const Spacer(),
                  StatusBadge(status: machine.status),
                ],
              ),
              const Spacer(),
              Text(
                machine.name,
                style: theme.textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                machine.muscleGroup,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formatEstimatedWait(estimateWaitSeconds(machine)),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (machine.waiting.isNotEmpty)
                    Expanded(
                      child: Text(
                        '${machine.waiting.length} waiting',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});
  final MachineStatus status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(context, status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            statusLabel(status),
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
