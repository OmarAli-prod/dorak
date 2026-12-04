import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/wait_estimator.dart';
import '../models/machine.dart';
import '../providers/machine_detail_provider.dart';
import '../providers/member_provider.dart';
import '../providers/read_status.dart';
import '../repositories/machine_repository.dart';
import '../repositories/queue_repository.dart';
import '../settings.dart';
import '../theme.dart';
import 'dashboard_screen.dart';
import 'format_wait.dart';

Future<void> openMachine(BuildContext context, String machineId) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => MachineDetailScreen(machineId: machineId),
    ),
  );
}

class MachineDetailScreen extends StatelessWidget {
  const MachineDetailScreen({super.key, required this.machineId});
  final String machineId;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => MachineDetailProvider(
      context.read<MachineRepository>(),
      context.read<QueueRepository>(),
      machineId,
    ),
    child: const _MachineDetailView(),
  );
}

class _MachineDetailView extends StatelessWidget {
  const _MachineDetailView();

  Future<void> _runCommand(
    BuildContext context,
    MachineDetailProvider provider,
    Future<bool> Function() action,
  ) async {
    await action();
    if (!context.mounted) return;
    final message = provider.commandMessage;
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _joinOrName(
    BuildContext context,
    MachineDetailProvider detail,
    MemberProvider member,
  ) async {
    final identity = member.identity;
    if (identity == null) return;
    if (identity.displayName == null) {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => const _NameDialog(),
      );
      if (name == null || !context.mounted) return;
      try {
        await member.saveDisplayName(name);
      } on FormatException {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter a name with 1–40 characters.')),
          );
        }
        return;
      } on Object {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not save your name. Try again.'),
            ),
          );
        }
        return;
      }
      if (!context.mounted || member.identity == null) return;
      await _runCommand(context, detail, () => detail.join(member.identity!));
      return;
    }
    await _runCommand(context, detail, () => detail.join(identity));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MachineDetailProvider>();
    final member = context.watch<MemberProvider>();
    final machine = provider.machine;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(
        title: Text(machine?.name ?? provider.machineId),
        actions: machine == null
            ? null
            : [
                ListenableBuilder(
                  listenable: settings,
                  builder: (context, _) {
                    final favourite = settings.favourites.contains(machine.id);
                    return IconButton(
                      tooltip: favourite
                          ? 'Remove from favourites'
                          : 'Add to favourites',
                      icon: Icon(
                        favourite ? Icons.star : Icons.star_border,
                        color: favourite ? brandGreen : null,
                      ),
                      onPressed: () => settings.toggleFavourite(machine.id),
                    );
                  },
                ),
              ],
      ),
      body: switch (provider.status) {
        ReadStatus.loading => const Center(child: CircularProgressIndicator()),
        ReadStatus.empty => _ReadFeedback(
          message: 'Machine not found.',
          retry: provider.retry,
        ),
        ReadStatus.error => _ReadFeedback(
          message: 'Could not load this machine.',
          retry: provider.retry,
        ),
        ReadStatus.ready => SafeArea(
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          _NowCard(machine: machine!),
                          const SizedBox(height: 16),
                          _TurnInfo(machine: machine),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          _QueueList(
                            machine: machine,
                            memberId: member.identity?.memberId,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    _NowCard(machine: machine!),
                    const SizedBox(height: 16),
                    _TurnInfo(machine: machine),
                    const SizedBox(height: 16),
                    _QueueList(
                      machine: machine,
                      memberId: member.identity?.memberId,
                    ),
                  ],
                ),
        ),
      },
      bottomNavigationBar:
          provider.status != ReadStatus.ready || machine == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: _actions(context, provider, member, machine),
            ),
    );
  }

  Widget _actions(
    BuildContext context,
    MachineDetailProvider provider,
    MemberProvider member,
    Machine machine,
  ) {
    if (member.status == MemberStatus.loading) {
      return const Center(heightFactor: 1, child: CircularProgressIndicator());
    }
    if (member.status == MemberStatus.error || member.identity == null) {
      return OutlinedButton(
        onPressed: member.load,
        child: const Text('Retry member profile'),
      );
    }
    final identity = member.identity!;
    final pending = provider.commandStatus == CommandStatus.pending;
    if (machine.occupant?.memberId == identity.memberId) {
      return FilledButton.icon(
        icon: const Icon(Icons.check),
        label: const Text("I'm done"),
        onPressed: pending
            ? null
            : () => _runCommand(
                context,
                provider,
                () =>
                    provider.done(identity.memberId, machine.occupant!.turnId),
              ),
      );
    }
    final position = machine.waiting.indexWhere(
      (entry) => entry.memberId == identity.memberId,
    );
    if (position >= 0) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'You are #${position + 1} · ${formatEstimatedWait(estimateWaitSeconds(machine, memberId: identity.memberId))}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          OutlinedButton(
            onPressed: pending
                ? null
                : () => _runCommand(
                    context,
                    provider,
                    () => provider.leave(
                      identity.memberId,
                      machine.waiting[position].entryId,
                    ),
                  ),
            child: const Text('Leave'),
          ),
        ],
      );
    }
    final free = machine.status == MachineStatus.free;
    return FilledButton.icon(
      icon: Icon(free ? Icons.play_arrow : Icons.group_add),
      label: Text(
        identity.displayName == null
            ? 'Set name to join'
            : free
            ? 'Start now'
            : 'Join queue · ${formatEstimatedWait(estimateWaitSeconds(machine))}',
      ),
      onPressed: pending ? null : () => _joinOrName(context, provider, member),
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
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          child: const Text('Back'),
        ),
      ],
    ),
  );
}

class _NowCard extends StatelessWidget {
  const _NowCard({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = statusColor(context, machine.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(Icons.fitness_center, size: 30, color: color),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusBadge(status: machine.status),
                  const SizedBox(height: 6),
                  Text(
                    machine.occupant == null
                        ? 'Nobody on it'
                        : 'In use by ${machine.occupant!.displayName}',
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    '${machine.id} · ${(machine.turnDurationSeconds + 59) ~/ 60} min per turn',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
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

class _TurnInfo extends StatelessWidget {
  const _TurnInfo({required this.machine});
  final Machine machine;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimated wait',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(formatEstimatedWait(estimateWaitSeconds(machine))),
          const SizedBox(height: 4),
          const Text(
            'Estimate uses full turns; elapsed turn time is not included.',
          ),
        ],
      ),
    ),
  );
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.machine, required this.memberId});
  final Machine machine;
  final String? memberId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Queue (${machine.waiting.length})',
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        if (machine.waiting.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No one waiting.',
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        for (var index = 0; index < machine.waiting.length; index++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(
              backgroundColor: machine.waiting[index].memberId == memberId
                  ? brandGreen
                  : theme.colorScheme.surfaceContainerHighest,
              foregroundColor: machine.waiting[index].memberId == memberId
                  ? brandBlack
                  : null,
              child: Text('${index + 1}'),
            ),
            title: Text(
              machine.waiting[index].memberId == memberId
                  ? 'You'
                  : machine.waiting[index].displayName,
              style: TextStyle(
                fontWeight: machine.waiting[index].memberId == memberId
                    ? FontWeight.w800
                    : FontWeight.w500,
              ),
            ),
            trailing: Text(
              formatEstimatedWait(
                estimateWaitSeconds(
                  machine,
                  memberId: machine.waiting[index].memberId,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your display name'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 40,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(hintText: 'Name shown in the queue'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Save and join'),
      ),
    ],
  );
}
