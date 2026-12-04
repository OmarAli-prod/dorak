import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../settings.dart';
import '../theme.dart';
import 'dashboard_screen.dart';

void openMachine(BuildContext context, Machine machine) {
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => MachineDetailScreen(machine: machine)),
  );
}

class MachineDetailScreen extends StatefulWidget {
  const MachineDetailScreen({super.key, required this.machine});
  final Machine machine;

  @override
  State<MachineDetailScreen> createState() => _MachineDetailScreenState();
}

class _MachineDetailScreenState extends State<MachineDetailScreen> {
  Machine get m => widget.machine;

  void _act(void Function() action, String message) {
    setState(action);
    machinesRevision.value++;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final info = [_NowCard(machine: m), const SizedBox(height: 16), _HowTo(m)];
    final queue = _QueueList(machine: m);

    return Scaffold(
      appBar: AppBar(
        title: Text(m.name),
        actions: [
          ListenableBuilder(
            listenable: settings,
            builder: (context, _) {
              final fav = settings.favourites.contains(m.id);
              return IconButton(
                tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
                icon: Icon(fav ? Icons.star : Icons.star_border,
                    color: fav ? brandGreen : null),
                onPressed: () => settings.toggleFavourite(m.id),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      child: ListView(
                          padding: const EdgeInsets.all(20), children: info)),
                  Expanded(
                      child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [queue])),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [...info, const SizedBox(height: 16), queue],
              ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: _actions(),
      ),
    );
  }

  Widget _actions() {
    if (m.currentUser == kMe) {
      return FilledButton.icon(
        icon: const Icon(Icons.check),
        label: const Text("I'm done"),
        onPressed: () => _act(m.done, m.queue.isEmpty
            ? 'Machine is free again.'
            : '${displayName(m.queue.first)} has been called.'),
      );
    }
    final pos = m.queue.indexOf(kMe);
    if (pos >= 0) {
      return Row(
        children: [
          Expanded(
            child: Text('You are #${pos + 1} · ~${m.waitFor(pos)} min',
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          OutlinedButton(
            onPressed: () => _act(() => m.leave(kMe), 'You left the queue.'),
            child: const Text('Leave'),
          ),
        ],
      );
    }
    final free = m.status == MachineStatus.free;
    return FilledButton.icon(
      icon: Icon(free ? Icons.play_arrow : Icons.group_add),
      label: Text(free ? 'Start now' : 'Join queue · ~${m.waitMinutes} min'),
      onPressed: () => _act(() => m.join(kMe),
          free ? 'Machine is yours. Tap done when finished.' : 'You joined the queue.'),
    );
  }
}

class _NowCard extends StatelessWidget {
  const _NowCard({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = machine;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: statusColor(context, m.status).withValues(alpha: 0.15),
              child: Icon(m.icon, size: 30, color: statusColor(context, m.status)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusBadge(status: m.status),
                  const SizedBox(height: 6),
                  Text(
                    m.currentUser == null
                        ? 'Nobody on it'
                        : '${displayName(m.currentUser!)} · ${m.currentRemaining} min left',
                    style: t.textTheme.titleMedium,
                  ),
                  Text('${m.id} · ${m.turnMinutes} min per turn',
                      style: t.textTheme.bodySmall
                          ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final m = machine;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Queue (${m.queue.length})', style: t.textTheme.titleLarge),
        const SizedBox(height: 8),
        if (m.queue.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('No one waiting.',
                style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
          ),
        for (var i = 0; i < m.queue.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: m.queue[i] == kMe
                  ? brandGreen
                  : t.colorScheme.surfaceContainerHighest,
              foregroundColor: m.queue[i] == kMe ? brandBlack : null,
              child: Text('${i + 1}'),
            ),
            title: Text(displayName(m.queue[i]),
                style: TextStyle(
                    fontWeight:
                        m.queue[i] == kMe ? FontWeight.w800 : FontWeight.w500)),
            trailing: Text('~${m.waitFor(i)} min',
                style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()])),
          ),
      ],
    );
  }
}

class _HowTo extends StatelessWidget {
  const _HowTo(this.machine);
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.menu_book_outlined, size: 20),
              const SizedBox(width: 8),
              Text('How to use', style: t.textTheme.titleMedium),
            ]),
            const SizedBox(height: 8),
            Text(machine.howTo, style: t.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
