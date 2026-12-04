import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final totalMin = workoutHistory.fold(0, (s, w) => s + w.minutes);
    final muted = TextStyle(color: t.colorScheme.onSurfaceVariant);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 36,
                    backgroundColor: brandGreen,
                    foregroundColor: brandBlack,
                    child: Text('OA',
                        style: TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profileName, style: t.textTheme.titleLarge),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.qr_code_2, size: 36),
                  title: const Text('Membership ID'),
                  subtitle: const Text(profileMemberId),
                  trailing: Text('Kiosk check-in', style: muted),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _Stat(value: '${workoutHistory.length}', label: 'Sessions'),
                  const SizedBox(width: 10),
                  _Stat(value: '${totalMin ~/ 60}h ${totalMin % 60}m', label: 'Trained'),
                  const SizedBox(width: 10),
                  const _Stat(value: 'Bench', label: 'Top machine'),
                ],
              ),
              const SizedBox(height: 24),
              Text('Workout history', style: t.textTheme.titleLarge),
              const SizedBox(height: 4),
              for (final w in workoutHistory)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_available),
                  title: Text(w.title),
                  subtitle: Text('${w.date} · ${w.machinesUsed} machines'),
                  trailing: Text('${w.minutes} min',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signed out.')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                child: Text(value,
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800, color: brandGreen)),
              ),
              Text(label,
                  style: t.textTheme.bodySmall
                      ?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}
